/*
This infrastructure as code is used for deployment of the networking resources in
the AWS platform.

In this IaC code, you will find the following items being set up and deployed:
- The Spoke VPCs
- The Transit Gateway Hub
- Security groups for Amazon EC2 Instance Connect Endpoint and ICMP traffic for the spoke VPCs
- EICE Endpoint for SSH from CloudShell to SPOKE1-VM01
*/

/* VPCs */

/* SPOKE-VPC-1 */
resource "aws_vpc" "spoke-vpc-1" {
  cidr_block = "10.100.0.0/16"

  tags = {
    Name = "SPOKE-VPC-1"
  }
}

/* SPOKE-VPC-2 */
resource "aws_vpc" "spoke-vpc-2" {
  cidr_block = "10.101.0.0/16"

  tags = {
    Name = "SPOKE-VPC-2"
  }
}

/* VPC Subnets */

/* Spoke-1-Subnet-1 */
resource "aws_subnet" "spoke-1-subnet-1" {
  vpc_id            = aws_vpc.spoke-vpc-1.id
  cidr_block        = "10.100.1.0/24"
  availability_zone = "us-east-1a"

  tags = {
    Name = "Spoke-1-Subnet-1"
  }
}

/* Spoke-1-Subnet-2 */
resource "aws_subnet" "spoke-1-subnet-2" {
  vpc_id            = aws_vpc.spoke-vpc-1.id
  cidr_block        = "10.100.2.0/24"
  availability_zone = "us-east-1b"

  tags = {
    Name = "Spoke-1-Subnet-2"
  }
}

/* Spoke-2-Subnet-1 */
resource "aws_subnet" "spoke-2-subnet-1" {
  vpc_id            = aws_vpc.spoke-vpc-2.id
  cidr_block        = "10.101.1.0/24"
  availability_zone = "us-east-1a"

  tags = {
    Name = "Spoke-2-Subnet-1"
  }
}

/* Spoke-2-Subnet-2 */
resource "aws_subnet" "spoke-2-subnet-2" {
  vpc_id            = aws_vpc.spoke-vpc-2.id
  cidr_block        = "10.101.2.0/24"
  availability_zone = "us-east-1b"

  tags = {
    Name = "Spoke-2-Subnet-2"
  }
}

/* Transit Gateway */

/* LAB-TRANSIT-GW */
resource "aws_ec2_transit_gateway" "lab-transit-gw" {
  description = "Transit gateway hub for the spoke VPCs in the network topology."

  tags = {
    Name = "LAB-TRANSIT-GW"
  }
}

/* Transit Gateway Attachment to Spoke-1-Subnet-1 in SPOKE-VPC-1 */
resource "aws_ec2_transit_gateway_vpc_attachment" "tgw-attachment-to-spoke-vpc-1" {
  subnet_ids         = [aws_subnet.spoke-1-subnet-1.id]
  transit_gateway_id = aws_ec2_transit_gateway.lab-transit-gw.id
  vpc_id             = aws_vpc.spoke-vpc-1.id

  tags = {
    Name = "tgw-attachment-to-spoke-vpc-1"
  }
}

/* Transit Gateway Attachment to Spoke-2-Subnet-1 in SPOKE-VPC-2 */
resource "aws_ec2_transit_gateway_vpc_attachment" "tgw-attachment-to-spoke-vpc-2" {
  subnet_ids         = [aws_subnet.spoke-2-subnet-1.id]
  transit_gateway_id = aws_ec2_transit_gateway.lab-transit-gw.id
  vpc_id             = aws_vpc.spoke-vpc-2.id

  tags = {
    Name = "tgw-attachment-to-spoke-vpc-2"
  }
}

/* Route Table Config (Using Each VPC's Existing Main Route Table) */

resource "aws_route" "spoke-vpc-1-tgw-route" {
  route_table_id         = aws_vpc.spoke-vpc-1.main_route_table_id
  destination_cidr_block = "10.0.0.0/8"
  transit_gateway_id     = aws_ec2_transit_gateway.lab-transit-gw.id

  depends_on = [aws_ec2_transit_gateway_vpc_attachment.tgw-attachment-to-spoke-vpc-1]
}

resource "aws_route" "spoke-vpc-2-tgw-route" {
  route_table_id         = aws_vpc.spoke-vpc-2.main_route_table_id
  destination_cidr_block = "10.0.0.0/8"
  transit_gateway_id     = aws_ec2_transit_gateway.lab-transit-gw.id

  depends_on = [aws_ec2_transit_gateway_vpc_attachment.tgw-attachment-to-spoke-vpc-2]
}

/* Security Groups */

/* EC2 Instance Connect Endpoint Security Group */
resource "aws_security_group" "eice-sg" {
  name        = "eice-sg"
  description = "Security group used for EICE service"
  vpc_id      = aws_vpc.spoke-vpc-1.id

  egress {
    description = "Allow SSH egress to SPOKE-VPC-1 target instances"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [aws_vpc.spoke-vpc-1.cidr_block]
  }

  tags = {
    Name = "eice-sg"
  }
}

/* vm01-sg Security Group */
resource "aws_security_group" "vm01-sg" {
  name        = "vm01-sg"
  description = "Binds EICE-SG to SPOKE1-VM01 for SSH access inbound"
  vpc_id      = aws_vpc.spoke-vpc-1.id

  ingress {
    description     = "Allow SSH from EICE"
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.eice-sg.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "vm01-sg"
  }
}

/* vpc-spoke1-allow-icmp-inbound */
resource "aws_security_group" "vpc-spoke1-allow-icmp-inbound" {
  name        = "vpc-spoke1-allow-icmp-inbound"
  description = "Permits ping traffic from SPOKE-VPC-2"
  vpc_id      = aws_vpc.spoke-vpc-1.id

  ingress {
    description = "Allow ICMP from 10.101.0.0/16"
    protocol    = "icmp"
    from_port   = -1
    to_port     = -1
    cidr_blocks = [aws_vpc.spoke-vpc-2.cidr_block]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "vpc-spoke1-allow-icmp-inbound"
  }
}

/* vpc-spoke2-allow-icmp-inbound */
resource "aws_security_group" "vpc-spoke2-allow-icmp-inbound" {
  name        = "vpc-spoke2-allow-icmp-inbound"
  description = "Permits ping traffic from SPOKE-VPC-1"
  vpc_id      = aws_vpc.spoke-vpc-2.id

  ingress {
    description = "Allow ICMP from 10.100.0.0/16"
    protocol    = "icmp"
    from_port   = -1
    to_port     = -1
    cidr_blocks = [aws_vpc.spoke-vpc-1.cidr_block]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "vpc-spoke2-allow-icmp-inbound"
  }
}

/* Amazon EC2 Instance Connect Endpoint */
resource "aws_ec2_instance_connect_endpoint" "eice" {
  subnet_id          = aws_subnet.spoke-1-subnet-1.id
  security_group_ids = [aws_security_group.eice-sg.id]

  tags = {
    Name = "VM01-EICE"
  }
}
