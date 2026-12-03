#!/bin/bash

function labiallow() {

    aws ec2 authorize-security-group-ingress \
        --group-id $LAB_EC2_INSTANCE_SEC_GROUP_INBOUND \
        --protocol tcp \
        --port 22 \
        --cidr $(curl -s https://checkip.amazonaws.com/)/32
}

function fn_aws_allow_ip_ssh() {
    myip=$(curl -s https://checkip.amazonaws.com/)
    ip=${1:-$myip}
    aws ec2 authorize-security-group-ingress \
        --group-id $AWS_SG_SSH_SELECTED_IPS \
        --protocol tcp \
        --port 22 \
        --cidr $ip/32
}

function ec2-list-amis-ubuntu() {

    aws ec2 describe-images \
        --region eu-west-1 \
        --filters Name=name,Values=ubuntu \
        --output json \
        --query 'Images[*].[ImageId,CreationDate,Name,Description]'
}

function ec2-list-amis-debian-bookworm() {
    aws ec2 describe-images \
        --region eu-west-1 \
        --owners "136693071363" \
        --image-ids ami-0715d656023fe21b4 \
        --output json \
        --query 'Images[*].[ImageId,CreationDate,Name,Description]'
}

function ec2-list-amis-debian-trixie() {
    aws ec2 describe-images \
        --region eu-west-1 \
        --owners "136693071363" \
        --image-ids ami-0e8be3ef4b6a1f0fd \
        --output json \
        --query 'Images[*].[ImageId,CreationDate,Name,Description]'
}



function ec2-create-dev-instance() {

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

fn_aws_list_ec2_instance_ids() {
    local instance_name="$1"
    aws ec2 describe-instances \
      --query "Reservations[].Instances[].InstanceId" \
      --output text
}

fn_aws_list_ec2_instance_names() {
    local instance_name="$1"
    aws ec2 describe-instances \
      --query 'Reservations[].Instances[].{Name: Tags[?Key==`Name`].Value[] | [0]}' \
      --output text
}

fn_aws_get_ec2_instance_id() {
    local instance_name="$1"
    aws ec2 describe-instances \
        --filters "Name=tag:Name,Values=$instance_name" \
        --query "Reservations[].Instances[].InstanceId" \
        --output text
}

fn_aws_get_ec2_public_ip() {
    local instance_name="$1"
    aws ec2 describe-instances \
        --filters "Name=tag:Name,Values=$instance_name" \
        --query "Reservations[].Instances[].PublicIpAddress" \
        --output text
}

fn_aws_start_and_add_ec2_to_hosts() {
    local instance_name="$1"
    local host_name="$2"
    
    local instance_id=$(fn_aws_get_ec2_instance_id "$instance_name")
    if [[ -z "$instance_id" ]]; then
        echo "Error: Instance with name '$instance_name' not found."
        return 1
    fi
    echo "Instance ID: $instance_id"
    
    (aws ec2 start-instances --instance-ids "$instance_id") &

    echo "Waiting for instance to be in 'running' state..."
    aws ec2 wait instance-running --instance-ids "$instance_id"
    echo "Instance is now running."
    
    local public_ip=$(fn_aws_get_ec2_public_ip "$instance_name")
    if [[ -z "$public_ip" ]]; then
        echo "Error: Public IP for instance '$instance_name' not found."
        return 1
    fi
    echo "Public IP: $public_ip"
    
    echo ""
    echo "Now run:"
    echo 'sudo sed -i "s/^.*'"${host_name}"'\\s*$/'"${public_ip}"'\    '"${host_name}"'/" /etc/hosts'
}

fn_aws_stop_ec2() {
    local instance_name="$1"
    
    local instance_id=$(fn_aws_get_ec2_instance_id "$instance_name")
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

fn_aws_attach_sg_to_ec2() {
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


fn_aws_list_all_created_resources() {
    local start_time end_time duration
    start_time=$(date +%s)

    echo "🔍 Scanning AWS account for user-created resources using AWS Resource Explorer..."
    echo "=================================================="

    local total_resources=0
    local retrieved_arns=()

    if ! command -v aws &>/dev/null; then
        echo "❌ AWS CLI is not installed. Please install it to use this function."
        return 1
    fi

    if ! aws resource-explorer-2 list-views --output text 2>/dev/null | grep -q "\.default$"; then
        echo "❌ No default AWS Resource Explorer view found in this account/Region."
        echo "Please set up AWS Resource Explorer before using this function."
        return 1
    fi

    echo "🔎 Querying AWS Resource Explorer..."

    local response_json
    response_json=$(aws resource-explorer-2 search --query "arn:aws:*" --output json 2>/dev/null) || {
        echo "❌ Failed to query AWS Resource Explorer."
        return 1
    }

    local arns
    arns=$(printf '%s\n' "${response_json}" | jq -r '.resources[].arn // empty' 2>/dev/null)
    if [[ -z "${arns}" ]]; then
        echo "No AWS resources found or AWS Resource Explorer has no data."
        echo "=================================================="
        return 0
    fi

    local filtered_arns
    filtered_arns=$(printf '%s\n' "$arns" | \
        grep -Ev "arn:aws:(iam::aws:|support:|a4b:|ses:)|" || true)

    local count
    count=$(printf "%s\n" "$filtered_arns" | grep -c . || true)

    if [[ ${count} -gt 0 ]]; then
        total_resources=${count}
        echo "✅ Found ${total_resources} user-created resource(s) via AWS Resource Explorer."
        retrieved_arns=(${(f)filtered_arns})
    else
        echo "✅ No user-created resources detected (everything filtered out as built-in)."
        retrieved_arns=()
    fi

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

