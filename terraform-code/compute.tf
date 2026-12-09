/*
This infrastructure as code is used for deployment of the EC2 instances under each of the
spoke VPC subnets. 
*/


/* SPOKE1-VM01 EC2 Instance */
resource "aws_instance" "SPOKE1-VM01" {
  ami                         = data.aws_ami.amazon_linux.id
  instance_type               = "t3.micro"
  subnet_id                   = aws_subnet.spoke-1-subnet-1.id
  vpc_security_group_ids      = [aws_security_group.vm01-sg.id]
  associate_public_ip_address = false

  tags = {
    Name = "SPOKE1-VM01"
  }
}

/* SPOKE1-VM02 EC2 Instance */
resource "aws_instance" "SPOKE1-VM02" {
  ami                         = data.aws_ami.amazon_linux.id
  instance_type               = "t3.micro"
  subnet_id                   = aws_subnet.spoke-1-subnet-2.id
  vpc_security_group_ids      = [aws_security_group.vpc-spoke1-allow-icmp-inbound.id]
  associate_public_ip_address = false

  tags = {
    Name = "SPOKE1-VM02"
  }
}

/* SPOKE2-VM01 EC2 Instance */
resource "aws_instance" "SPOKE2-VM01" {
  ami                         = data.aws_ami.amazon_linux.id
  instance_type               = "t3.micro"
  subnet_id                   = aws_subnet.spoke-2-subnet-1.id
  vpc_security_group_ids      = [aws_security_group.vpc-spoke2-allow-icmp-inbound.id]
  associate_public_ip_address = false

  tags = {
    Name = "SPOKE2-VM01"
  }
}

/* SPOKE2-VM02 EC2 Instance */
resource "aws_instance" "SPOKE2-VM02" {
  ami                         = data.aws_ami.amazon_linux.id
  instance_type               = "t3.micro"
  subnet_id                   = aws_subnet.spoke-2-subnet-2.id
  vpc_security_group_ids      = [aws_security_group.vpc-spoke2-allow-icmp-inbound.id]
  associate_public_ip_address = false

  tags = {
    Name = "SPOKE2-VM02"
  }
}
