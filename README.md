# Architecture Diagram
```mermaid
flowchart TB
    subgraph REGION["AWS Region: us-east-1 (Northern Virginia)"]
        direction TB

        subgraph TGW_ZONE["Transit Gateway Layer"]
            TGW["<b>LAB-TRANSIT-GW</b><br/>AWS Transit Gateway"]
        end

        subgraph SPOKE1["<b>VPC-SPOKE-1</b><br/>10.100.0.0/16"]
            direction TB
            RT1["<b>Route Table: VPC-SPOKE-1-RT</b><br/>UDR: 10.0.0.0/8 &rarr; LAB-TRANSIT-GW"]

            subgraph S1_SUB1["Spoke1-Subnet-1 (10.100.1.0/24)"]
                VM1["<b>SPOKE1-VM01</b><br/>SG: vm01-sg (SSH from eice-sg)"]
                EICE["<b>EC2 Instance Connect Endpoint</b><br/>SG: eice-sg (No rules; CloudShell SSH)"]
            end

            subgraph S1_SUB2["Spoke1-Subnet-2 (10.100.2.0/24)"]
                VM2["<b>SPOKE1-VM02</b><br/>SG: vpc-spoke1-allow-icmp-inbound<br/>(ICMPv4 from 10.101.0.0/16)"]
            end
        end

        subgraph SPOKE2["<b>VPC-SPOKE-2</b><br/>10.101.0.0/16"]
            direction TB
            RT2["<b>Route Table: VPC-SPOKE-2-RT</b><br/>UDR: 10.0.0.0/8 &rarr; LAB-TRANSIT-GW"]

            subgraph S2_SUB1["Spoke2-Subnet-1 (10.101.1.0/24)"]
                VM3["<b>SPOKE2-VM01</b><br/>SG: vpc-spoke2-allow-icmp-inbound<br/>(ICMPv4 from 10.100.0.0/16)"]
            end

            subgraph S2_SUB2["Spoke2-Subnet-2 (10.101.2.0/24)"]
                VM4["<b>SPOKE2-VM02</b><br/>SG: vpc-spoke2-allow-icmp-inbound<br/>(ICMPv4 from 10.100.0.0/16)"]
            end
        end
    end

    S1_SUB1 <-->|"TGW VPC Attachment"| TGW
    S2_SUB1 <-->|"TGW VPC Attachment"| TGW
    EICE -.->|"SSH via EICE"| VM1
```
