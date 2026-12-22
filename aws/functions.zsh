#!/bin/bash

# function labiallow() {
# 
#     aws ec2 authorize-security-group-ingress \
#         --group-id $LAB_EC2_INSTANCE_SEC_GROUP_INBOUND \
#         --protocol tcp \
#         --port 22 \
#         --cidr $(curl -s https://checkip.amazonaws.com/)/32
# }

function fn_aws_allow_ip_to_sg() {
    sg_id=${1:-$AWS_SG_SSH_SELECTED_IPS}
    myip=$(curl -s https://checkip.amazonaws.com/)
    ip=${2:-$myip}
    echo "Allowing $ip on $sg_id:"
    aws ec2 authorize-security-group-ingress \
        --group-id $sg_id \
        --protocol tcp \
        --port 22 \
        --cidr $ip/32
}

function fn_aws_list_amis_ubuntu() {
    aws ec2 describe-images \
        --region eu-west-1 \
        --filters Name=name,Values=ubuntu \
        --output json \
        --query 'Images[*].[ImageId,CreationDate,Name,Description]'
}

function fn_aws_list_amis_bookworm() {
    aws ec2 describe-images \
        --region eu-west-1 \
        --owners "136693071363" \
        --image-ids ami-0715d656023fe21b4 \
        --output json \
        --query 'Images[*].[ImageId,CreationDate,Name,Description]'
}

function fn_aws_list_amis_trixie() {
    aws ec2 describe-images \
        --region eu-west-1 \
        --owners "136693071363" \
        --image-ids ami-0e8be3ef4b6a1f0fd \
        --output json \
        --query 'Images[*].[ImageId,CreationDate,Name,Description]'
}

function fn_aws_ec2_list_amis_debian_eu_west_1() {
    aws ec2 describe-images \
        --region eu-west-1 \
        --owners "136693071363" \
        --output table \
        --query 'Images[*].[ImageId,CreationDate,Name,Description]'
}

function fn_aws_create_dev_instance() {

    vpcid="vpc-bc785fda"
    snetid="subnet-f17616b9"
    #ami="ami-07e712e7bf719ef62"
    #ami="ami-0ba660230d1bb4e66"
    ami="ami-08031206a0ff5a6ac"
    sgid="sg-022030755305e1a57"
    keypairname="aws-kkl-spinner1"
    instance_type="m6i.large"
    #instance_type="t2.nano"

    aws ec2 run-instances \
    --image-id $ami \
    --count 1 \
    --instance-type $instance_type \
    --key-name $keypairname \
    --security-group-ids $sgid \
    --subnet-id $snetid \
    --block-device-mappings "[{\"DeviceName\":\"/dev/sdf\",\"Ebs\":{\"VolumeSize\":30,\"DeleteOnTermination\":true}}]" \
    --tag-specifications \
        'ResourceType=instance,Tags=[{Key=Name,Value=devl}]' \
        'ResourceType=volume,Tags=[{Key=Name,Value=devl-disk}]'

}

# fn_aws_list_ec2_instance_ids() {
#     local instance_name="$1"
#     aws ec2 describe-instances \
#       --query "Reservations[].Instances[].InstanceId" \
#       --output text
# }

function fn_aws_list_ec2_instance() {
    local instance_name="$1"
    aws ec2 describe-instances \
      --query 'Reservations[].Instances[].{
          Id: InstanceId, 
          ip: PublicIpAddress, 
          Name: Tags[?Key==`Name`].Value[] | [0],
          State: State.Name
        }' \
      --output text
}

function fn_aws_get_sg_id_by_name() {
    local name="$1"

    aws ec2 describe-security-groups \
        --filters "Name=tag:Name,Values=$name" \
        --query='SecurityGroups[].GroupId' \
        --output text
}

function fn_aws_get_ec2_instance_id_by_name() {
    local instance_name="$1"
    aws ec2 describe-instances \
        --filters "Name=tag:Name,Values=$instance_name" \
        --query "Reservations[].Instances[].InstanceId" \
        --output text
}

function fn_aws_get_ec2_public_ip_by_name() {
    local instance_name="$1"
    aws ec2 describe-instances \
        --filters "Name=tag:Name,Values=$instance_name" \
        --query "Reservations[].Instances[].PublicIpAddress" \
        --output text
}

function fn_aws_start_and_add_ec2_to_hosts() {
    local instance_name="$1"
    local host_name="$2"
    
    local instance_id=$(fn_aws_get_ec2_instance_id_by_name "$instance_name")
    if [[ -z "$instance_id" ]]; then
        echo "Error: Instance with name '$instance_name' not found."
        return 1
    fi
    echo "Instance ID: $instance_id"
    
    (aws ec2 start-instances --instance-ids "$instance_id") &

    echo "Waiting for instance to be in 'running' state..."
    aws ec2 wait instance-running --instance-ids "$instance_id"
    echo "Instance is now running."
    
    local public_ip=$(fn_aws_get_ec2_public_ip_by_name "$instance_name")
    if [[ -z "$public_ip" ]]; then
        echo "Error: Public IP for instance '$instance_name' not found."
        return 1
    fi
    echo "Public IP: $public_ip"
    
    echo ""
    echo "Now run:"
    echo 'sudo sed -i "s/^.*'"${host_name}"'\\s*$/'"${public_ip}"'\    '"${host_name}"'/" /etc/hosts'
}

function fn_aws_stop_ec2() {
    local instance_name="$1"
    
    local instance_id=$(fn_aws_get_ec2_instance_id_by_name "$instance_name")
    if [[ -z "$instance_id" ]]; then
        echo "Error: Instance with name '$instance_name' not found."
        return 1
    fi
    echo "Instance ID: $instance_id"
    
    (aws ec2 stop-instances --instance-ids "$instance_id") &

    echo "Waiting for instance to be in 'stopped' state..."
    aws ec2 wait instance-stopped --instance-ids "$instance_id"
    echo "Instance is now stopped."
}

function fn_aws_attach_sg_to_ec2() {
  if [[ $# -ne 2 || -z ${1:-} || -z ${2:-} ]]; then
    printf 'Usage: fn_aws_ec2_attach_sg <security-group-id> <instance-id> 
' >&2
    return 2
  fi

  local security_group_id=$1
  local instance_id=$2
  local current_groups
  local -a groups

  current_groups=$(aws ec2 describe-instances \
    --instance-ids "$instance_id" \
    --query 'Reservations[0].Instances[0].SecurityGroups[].GroupId' \
    --output text) || return $?

  # AWS CLI text output separates IDs with tabs; read handles that as whitespace.
  read -r -A groups <<< "$current_groups"

  local group
  for group in "${groups[@]}"; do
    if [[ $group == "$security_group_id" ]]; then
      return 0
    fi
  done

  groups+=("$security_group_id")

  aws ec2 modify-instance-attribute \
    --instance-id "$instance_id" \
    --groups "${groups[@]}"
}

function fn_aws_list_all_created_resources() {
    local start_time end_time duration
    start_time=$(date +%s)

    echo "🔍 Scanning AWS account for user-created resources using individual AWS CLI commands..."
    echo "=================================================="

    local total_resources=0
    local retrieved_arns=()

    if ! command -v aws &>/dev/null; then
        echo "❌ AWS CLI is not installed. Please install it to use this function."
        return 1
    fi

    echo "🔎 Querying individual AWS services..."
    echo ""

    # Function to safely add resources and deduplicate
    add_resource() {
        local arn="$1"
        local name="$2"
        local found=0
        for existing in "${retrieved_arns[@]}"; do
            [[ "$existing" == "$arn" ]] && { found=1; break; }
        done
        if [[ $found -eq 0 ]]; then
            retrieved_arns+=("$arn")
            [[ -n "$name" ]] && echo "  • $name - $arn" || echo "  • $arn"
        fi
    }

    # EC2 Instances
    echo "📊 EC2 Instances:"
    local ec2_instances
    ec2_instances=$(aws ec2 describe-instances --query 'Reservations[*].Instances[*].[InstanceId, InstanceType, State.Name, LaunchTime]' --output text 2>/dev/null || true)
    if [[ -n "$ec2_instances" ]]; then
        while IFS=$'\t' read -r instance_id type state launch_time; do
            local arn="arn:aws:ec2:$(aws configure get region 2>/dev/null || aws ec2 describe-availability-zones --query 'AvailabilityZones[0].RegionName' --output text 2>/dev/null):$(aws sts get-caller-identity --query 'Account' --output text 2>/dev/null):instance/$instance_id"
            add_resource "$arn" "EC2 Instance $instance_id ($type)"
        done <<< "$ec2_instances"
        total_resources=$((total_resources + $(echo "$ec2_instances" | grep -c . || echo 0)))
    else
        echo "  No EC2 instances found"
    fi
    echo ""

    # EC2 Key Pairs
    echo "🔑 EC2 Key Pairs:"
    local ec2_key_pairs
    ec2_key_pairs=$(aws ec2 describe-key-pairs --query 'KeyPairs[*].[KeyName, KeyFingerprint]' --output text 2>/dev/null || true)
    if [[ -n "$ec2_key_pairs" ]]; then
        while IFS=$'\t' read -r key_name fingerprint; do
            local arn="arn:aws:ec2:$(aws configure get region 2>/dev/null || aws ec2 describe-availability-zones --query 'AvailabilityZones[0].RegionName' --output text 2>/dev/null):$(aws sts get-caller-identity --query 'Account' --output text 2>/dev/null):key-pair/$key_name"
            add_resource "$arn" "EC2 Key Pair $key_name"
        done <<< "$ec2_key_pairs"
        total_resources=$((total_resources + $(echo "$ec2_key_pairs" | grep -c . || echo 0)))
    else
        echo "  No EC2 key pairs found"
    fi
    echo ""

    # EC2 Volumes (EBS)
    echo "💾 EC2 EBS Volumes:"
    local ec2_volumes
    ec2_volumes=$(aws ec2 describe-volumes --query 'Volumes[*].[VolumeId, Size, State]' --output text 2>/dev/null || true)
    if [[ -n "$ec2_volumes" ]]; then
        while IFS=$'\t' read -r volume_id size state; do
            local arn="arn:aws:ec2:$(aws configure get region 2>/dev/null || aws ec2 describe-availability-zones --query 'AvailabilityZones[0].RegionName' --output text 2>/dev/null):$(aws sts get-caller-identity --query 'Account' --output text 2>/dev/null):volume/$volume_id"
            add_resource "$arn" "EBS Volume $volume_id ($size GB, $state)"
        done <<< "$ec2_volumes"
        total_resources=$((total_resources + $(echo "$ec2_volumes" | grep -c . || echo 0)))
    else
        echo "  No EBS volumes found"
    fi
    echo ""

    # EC2 Security Groups (custom only, skip default)
    echo "🛡️  EC2 Security Groups:"
    local ec2_sgs
    ec2_sgs=$(aws ec2 describe-security-groups --query 'SecurityGroups[?GroupName!=`default`].[GroupId, GroupName]' --output text 2>/dev/null || true)
    if [[ -n "$ec2_sgs" ]]; then
        while IFS=$'\t' read -r group_id group_name; do
            local arn="arn:aws:ec2:$(aws configure get region 2>/dev/null || aws ec2 describe-availability-zones --query 'AvailabilityZones[0].RegionName' --output text 2>/dev/null):$(aws sts get-caller-identity --query 'Account' --output text 2>/dev/null):security-group/$group_id"
            add_resource "$arn" "Security Group $group_name"
        done <<< "$ec2_sgs"
        total_resources=$((total_resources + $(echo "$ec2_sgs" | grep -c . || echo 0)))
    else
        echo "  No custom security groups found"
    fi
    echo ""

    # EC2 VPCs (custom only, not default)
    echo "🏢 EC2 VPCs:"
    local ec2_vpcs
    ec2_vpcs=$(aws ec2 describe-vpcs --query 'Vpcs[?IsDefault==`false`].[VpcId, CidrBlock]' --output text 2>/dev/null || true)
    if [[ -n "$ec2_vpcs" ]]; then
        while IFS=$'\t' read -r vpc_id cidr; do
            local arn="arn:aws:ec2:$(aws configure get region 2>/dev/null || aws ec2 describe-availability-zones --query 'AvailabilityZones[0].RegionName' --output text 2>/dev/null):$(aws sts get-caller-identity --query 'Account' --output text 2>/dev/null):vpc/$vpc_id"
            add_resource "$arn" "VPC $vpc_id ($cidr)"
        done <<< "$ec2_vpcs"
        total_resources=$((total_resources + $(echo "$ec2_vpcs" | grep -c . || echo 0)))
    else
        echo "  No custom VPCs found"
    fi
    echo ""

    # EC2 Subnets
    echo "🏗️  EC2 Subnets:"
    local ec2_subnets
    ec2_subnets=$(aws ec2 describe-subnets --query 'Subnets[*].[SubnetId, VpcId, CidrBlock]' --output text 2>/dev/null || true)
    if [[ -n "$ec2_subnets" ]]; then
        while IFS=$'\t' read -r subnet_id vpc_id cidr; do
            local arn="arn:aws:ec2:$(aws configure get region 2>/dev/null || aws ec2 describe-availability-zones --query 'AvailabilityZones[0].RegionName' --output text 2>/dev/null):$(aws sts get-caller-identity --query 'Account' --output text 2>/dev/null):subnet/$subnet_id"
            add_resource "$arn" "Subnet $subnet_id"
        done <<< "$ec2_subnets"
        total_resources=$((total_resources + $(echo "$ec2_subnets" | grep -c . || echo 0)))
    else
        echo "  No subnets found"
    fi
    echo ""

    # Lambda Functions
    echo "⚡ Lambda Functions:"
    local lambda_functions
    lambda_functions=$(aws lambda list-functions --query 'Functions[*].[FunctionName, Runtime, LastModifiedTime]' --output text 2>/dev/null || true)
    if [[ -n "$lambda_functions" ]]; then
        while IFS=$'\t' read -r func_name runtime last_modified; do
            local arn
            arn=$(aws lambda get-function --function-name "$func_name" --query 'Configuration.FunctionArn' --output text 2>/dev/null || echo "arn:aws:lambda:$(aws configure get region 2>/dev/null):$(aws sts get-caller-identity --query 'Account' --output text 2>/dev/null):function:$func_name")
            add_resource "$arn" "Lambda Function $func_name ($runtime)"
        done <<< "$lambda_functions"
        total_resources=$((total_resources + $(echo "$lambda_functions" | grep -c . || echo 0)))
    else
        echo "  No Lambda functions found"
    fi
    echo ""

    # S3 Buckets (skip aws- and -logs- buckets as they're typically AWS managed)
    echo "📦 S3 Buckets:"
    local s3_buckets
    s3_buckets=$(aws s3api list-buckets --query 'Buckets[*].Name' --output text 2>/dev/null || true)
    if [[ -n "$s3_buckets" ]]; then
        local bucket_count=0
        while IFS= read -r bucket_name; do
            # Skip buckets that look like AWS managed (aws- prefix or -logs suffix)
            if [[ ! "$bucket_name" =~ ^aws- ]] && [[ ! "$bucket_name" =~ -logs$ ]]; then
                local arn="arn:aws:s3:::$bucket_name"
                add_resource "$arn" "S3 Bucket $bucket_name"
                bucket_count=$((bucket_count + 1))
            fi
        done <<< "$s3_buckets"
        total_resources=$((total_resources + bucket_count))
    else
        echo "  No S3 buckets found"
    fi
    echo ""

    # IAM Users (custom users only, exclude AWS service-linked roles/users)
    echo "👤 IAM Users:"
    local iam_users
    iam_users=$(aws iam list-users --query 'Users[?contains(UserName,`/`)==`false`].[UserName]' --output text 2>/dev/null || true)
    if [[ -n "$iam_users" ]]; then
        while IFS= read -r user_name; do
            local arn="arn:aws:iam::$(aws sts get-caller-identity --query 'Account' --output text 2>/dev/null):user/$user_name"
            add_resource "$arn" "IAM User $user_name"
        done <<< "$iam_users"
        total_resources=$((total_resources + $(echo "$iam_users" | grep -c . || echo 0)))
    else
        echo "  No IAM users found"
    fi
    echo ""

    # IAM Roles (custom roles only, exclude AWS managed)
    echo "🔐 IAM Roles:"
    local iam_roles
    iam_roles=$(aws iam list-roles --query 'Roles[?contains(RoleName,`/`)==`false` && starts_with(RoleName,`AWS`)==`false`].[RoleName, Description]' --output text 2>/dev/null || true)
    if [[ -n "$iam_roles" ]]; then
        while IFS=$'\t' read -r role_name description; do
            local arn="arn:aws:iam::$(aws sts get-caller-identity --query 'Account' --output text 2>/dev/null):role/$role_name"
            add_resource "$arn" "IAM Role $role_name"
        done <<< "$iam_roles"
        total_resources=$((total_resources + $(echo "$iam_roles" | grep -c . || echo 0)))
    else
        echo "  No custom IAM roles found"
    fi
    echo ""

    # IAM Policies (custom policies only)
    echo "📜 IAM Policies:"
    local iam_policies
    iam_policies=$(aws iam list-policies --scope Local --query 'Policies[*].[PolicyName, Description]' --output text 2>/dev/null || true)
    if [[ -n "$iam_policies" ]]; then
        while IFS=$'\t' read -r policy_name description; do
            local arn="arn:aws:iam::$(aws sts get-caller-identity --query 'Account' --output text 2>/dev/null):policy/$policy_name"
            add_resource "$arn" "IAM Policy $policy_name"
        done <<< "$iam_policies"
        total_resources=$((total_resources + $(echo "$iam_policies" | grep -c . || echo 0)))
    else
        echo "  No custom IAM policies found"
    fi
    echo ""

    # RDS DB Instances
    echo "🗄️  RDS DB Instances:"
    local rds_instances
    rds_instances=$(aws rds describe-db-instances --query 'DBInstances[*].[DBInstanceIdentifier, DBInstanceClass, Engine]' --output text 2>/dev/null || true)
    if [[ -n "$rds_instances" ]]; then
        while IFS=$'\t' read -r db_id class engine; do
            local arn=$(aws rds describe-db-instances --db-instance-identifier "$db_id" --query 'DBInstances[0].DBInstanceArn' --output text 2>/dev/null || echo "arn:aws:rds:$(aws configure get region 2>/dev/null):$(aws sts get-caller-identity --query 'Account' --output text 2>/dev/null):db:$db_id")
            add_resource "$arn" "RDS Instance $db_id ($class, $engine)"
        done <<< "$rds_instances"
        total_resources=$((total_resources + $(echo "$rds_instances" | grep -c . || echo 0)))
    else
        echo "  No RDS instances found"
    fi
    echo ""

    # DynamoDB Tables
    echo "📊 DynamoDB Tables:"
    local dynamodb_tables
    dynamodb_tables=$(aws dynamodb list-tables --query 'TableNames[*]' --output text 2>/dev/null || true)
    if [[ -n "$dynamodb_tables" ]]; then
        while IFS= read -r table_name; do
            local arn="arn:aws:dynamodb:$(aws configure get region 2>/dev/null):$(aws sts get-caller-identity --query 'Account' --output text 2>/dev/null):table/$table_name"
            add_resource "$arn" "DynamoDB Table $table_name"
        done <<< "$dynamodb_tables"
        total_resources=$((total_resources + $(echo "$dynamodb_tables" | grep -c . || echo 0)))
    else
        echo "  No DynamoDB tables found"
    fi
    echo ""

    # SQS Queues
    echo "📬 SQS Queues:"
    local sqs_queues
    sqs_queues=$(aws sqs list-queues --query 'QueueUrls[*]' --output text 2>/dev/null || true)
    if [[ -n "$sqs_queues" ]]; then
        while IFS= read -r queue_url; do
            local queue_name=${queue_url##*/}
            local arn="arn:aws:sqs:$(aws configure get region 2>/dev/null):$(aws sts get-caller-identity --query 'Account' --output text 2>/dev/null):$queue_name"
            add_resource "$arn" "SQS Queue $queue_name"
        done <<< "$sqs_queues"
        total_resources=$((total_resources + $(echo "$sqs_queues" | grep -c . || echo 0)))
    else
        echo "  No SQS queues found"
    fi
    echo ""

    # SNS Topics
    echo "📢 SNS Topics:"
    local sns_topics
    sns_topics=$(aws sns list-topics --query 'Topics[*].[TopicArn]' --output text 2>/dev/null || true)
    if [[ -n "$sns_topics" ]]; then
        while IFS= read -r topic_arn; do
            # Skip AWS managed SNS topics
            if [[ ! "$topic_arn" =~ :sns:[^:]+:aws- || ! "$topic_arn" =~ :sns:[^:]+:amazon. ]]; then
                add_resource "$topic_arn" "SNS Topic"
            fi
        done <<< "$sns_topics"
        total_resources=$((total_resources + $(echo "$sns_topics" | grep -c . || echo 0)))
    else
        echo "  No SNS topics found"
    fi
    echo ""

    # CloudFormation Stacks
    echo "☁️  CloudFormation Stacks:"
    local cfn_stacks
    cfn_stacks=$(aws cloudformation list-stacks --stack-status-filter CREATE_COMPLETE UPDATE_COMPLETE --query 'StackSummaries[*].[StackName, StackStatus]' --output text 2>/dev/null || true)
    if [[ -n "$cfn_stacks" ]]; then
        while IFS=$'\t' read -r stack_name status; do
            local arn="arn:aws:cloudformation:$(aws configure get region 2>/dev/null):$(aws sts get-caller-identity --query 'Account' --output text 2>/dev/null):stack/$stack_name"
            add_resource "$arn" "CloudFormation Stack $stack_name ($status)"
        done <<< "$cfn_stacks"
        total_resources=$((total_resources + $(echo "$cfn_stacks" | grep -c . || echo 0)))
    else
        echo "  No CloudFormation stacks found"
    fi
    echo ""

    # ECR Repositories
    echo "🏢 ECR Repositories:"
    local ecr_repos
    ecr_repos=$(aws ecr describe-repositories --query 'repositories[*].repositoryName' --output text 2>/dev/null || true)
    if [[ -n "$ecr_repos" ]]; then
        while IFS= read -r repo_name; do
            local arn="arn:aws:ecr:$(aws configure get region 2>/dev/null):$(aws sts get-caller-identity --query 'Account' --output text 2>/dev/null):repository/$repo_name"
            add_resource "$arn" "ECR Repository $repo_name"
        done <<< "$ecr_repos"
        total_resources=$((total_resources + $(echo "$ecr_repos" | grep -c . || echo 0)))
    else
        echo "  No ECR repositories found"
    fi
    echo ""

    # ECS Clusters
    echo "🐳 ECS Clusters:"
    local ecs_clusters
    ecs_clusters=$(aws ecs list-clusters --query 'clusterArns[*]' --output text 2>/dev/null || true)
    if [[ -n "$ecs_clusters" ]]; then
        while IFS= read -r cluster_arn; do
            # Extract cluster name
            local cluster_name=${cluster_arn##*:}
            add_resource "$cluster_arn" "ECS Cluster $cluster_name"
        done <<< "$ecs_clusters"
        total_resources=$((total_resources + $(echo "$ecs_clusters" | grep -c . || echo 0)))
    else
        echo "  No ECS clusters found"
    fi
    echo ""

    # API Gateway Rest APIs
    echo "🌐 API Gateway APIs:"
    local api_gateway_apis
    api_gateway_apis=$(aws apigateway get-rest-apis --query 'items[*].[id, name]' --output text 2>/dev/null || true)
    if [[ -n "$api_gateway_apis" ]]; then
        while IFS=$'\t' read -r api_id name; do
            local arn="arn:aws:apigateway:$(aws configure get region 2>/dev/null):/restapis/$api_id"
            add_resource "$arn" "API Gateway $name"
        done <<< "$api_gateway_apis"
        total_resources=$((total_resources + $(echo "$api_gateway_apis" | grep -c . || echo 0)))
    else
        echo "  No API Gateway APIs found"
    fi
    echo ""

    # Application Auto Scaling Scalable Targets (excluding AWS managed services)
    echo "📈 Application Auto Scaling:"
    local scaling_targets
    scaling_targets=$(aws application-autoscaling describe-scalable-targets --query 'ScalableTargets[?ServiceNamespace!=`dynamodb` && ServiceNamespace!=`rds`].[ResourceId, ServiceNamespace]' --output text 2>/dev/null || true)
    if [[ -n "$scaling_targets" ]]; then
        while IFS=$'\t' read -r resource_id namespace; do
            local arn="arn:aws:autoscaling:$(aws configure get region 2>/dev/null):$(aws sts get-caller-identity --query 'Account' --output text 2>/dev/null):resource:$namespace/$resource_id"
            add_resource "$arn" "Auto Scaling Target ($namespace): $resource_id"
        done <<< "$scaling_targets"
        total_resources=$((total_resources + $(echo "$scaling_targets" | grep -c . || echo 0)))
    else
        echo "  No Application Auto Scaling targets found"
    fi
    echo ""

    end_time=$(date +%s)
    duration=$((end_time - start_time))

    echo "=================================================="
    echo "✅ Scan complete!"
    echo "Total user-created resources found: ${total_resources}"
    echo "Duration: ${duration} seconds"
    echo ""
    if [[ ${#retrieved_arns[@]} -gt 0 ]] && [[ "${total_resources}" -le 10 ]]; then
        echo "Resources:"
        printf '  • %s\n' "${retrieved_arns[@]}"
        echo ""
    fi
}

if [[ -n "${ZSH_VERSION}" ]]; then
    autoload -U compinit
    compinit
fi

