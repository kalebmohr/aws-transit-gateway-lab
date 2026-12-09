# Architecture Diagram
```mermaid
flowchart TB
    subgraph TGW_ZONE["AWS Transit Gateway Layer"]
        TGW["<b>LAB-TRANSIT-GW</b><br/>Transit Gateway"]
    end

    subgraph SPOKE1["<b>VPC-SPOKE-1</b><br/>10.100.0.0/16"]
        direction LR
        subgraph S1_SUB1["Spoke1-Subnet-1<br/>10.100.1.0/24"]
            VM1["AWS-SPOKE1-VM01"]
        end
        subgraph S1_SUB2["Spoke1-Subnet-2<br/>10.100.2.0/24"]
            VM2["AWS-SPOKE1-VM02"]
        end
    end

    subgraph SPOKE2["<b>VPC-SPOKE-2</b><br/>10.101.0.0/16"]
        direction LR
        subgraph S2_SUB1["Spoke2-Subnet-1<br/>10.101.1.0/24"]
            VM3["AWS-SPOKE2-VM01"]
        end
        subgraph S2_SUB2["Spoke2-Subnet-2<br/>10.101.2.0/24"]
            VM4["AWS-SPOKE2-VM02"]
        end
    end

    SPOKE1 <-->|"VPC Attachment"| TGW
    SPOKE2 <-->|"VPC Attachment"| TGW
```
