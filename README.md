# AWS Transit Gateway Lab - Hub and Spoke Topology
This is a lab AWS network architecture that I built, to demonstrate a simple hub and spoke cloud network topology using AWS transit gateway (for the hub), and VPCs (for the spokes). The deployment can be replicated using the Terraform IaC I put together and dropped under the `terraform-code` folder.

## Personal Disclaimer
`⚠️ A little word of caution:` This is a baseline cloud network architecture to test in a lab environment. It is not designed for production enterprise use. No security hardening of any kind has been performed here. I do not recommend taking this design and using it in a production environment, because of the lack of proper security controls, and this solution does not necessarily scale well for a very large network topology. You're better off using AWS Cloud WAN if you have a huge number of VPCs to interconnect in a hub and spoke topology. This kind of deployment could be used for a medium-sized network, provided you have proper cloud and network security controls in place. I'm not responsible for anyone's poor judgement!

# Architecture Diagram
Here is the basic architecture diagram showing the AWS deployment in Mermaid format. (Yes, I used AI to help me make this mermaid diagram! Judge me if you will!)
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

# Network Design Explained
Let's get into the what, the why, and the how about this cloud network design. Everything I write here is going to speak from my passion for networking, cloud, and technology overall, so I do want to apologize to those ahead of time who were expecting an AI-written `README.md` file. This also gave me the chance to express my understanding for this stuff, and help me solidify it, while hopefully teaching others some basics here.

## Use Case - AWS VPCs
Amazon VPCs (Virtual Private Clouds) are virtual networks. If you're a network engineer reading this, you use VPCs to create virtual layer 3 domains in the AWS cloud. To those who are not a network engineer, a VPC is simply a container that holds an IP address space. If you are familiar with Microsoft Azure cloud, which is where a lot of my cloud networking background has been, we call these VNets, or Virtual Networks. AWS's version of a virtual network is a VPC.

`Why Use VPCs?`: We use VPCs to create IP address space, to split up multiple networks into chunks, for very specific reasons. Every use case is different when it comes to using a VPC. Here are some of the common use cases:
- Splitting up microservices into logical IP groups (Ex: a set of databases gets placed on VPC-A)
- Splitting up resources into multiple regions: (Ex: VPC-A holds `us-east-1` network-connected resources, VPC-B holds `us-west-1` network-connected resources, etc)
- Splitting up resources by device type or purpose: (Ex: VPC-A contains a large set of web servers, VPC-B contains a set of virtual desktop infrastructure)

Typically, the decision to define a VPC schema is left up to a group of people working together from cloud, platform engineering, networking, and security teams. It is very rare for a single individual to make that final decision, and my recommendation to anybody who is part of a cloud design, is to collaborate with all silos who will be responsible for managing the product, along with getting an understanding of what the goals are of the business (non-technical) side, in order to design the right solution that fits the needs and meets the goals, without being too overcomplex or missing out on scalability needs.

### Subnets inside VPCs
Whenever you make a VPC, you define a top-level CIDR range. For example, `10.0.0.0/16` is a common configuration I see (even though I don't recommend it, always do something more specific like `10.15.0.0/16` if you want better security through obscurity!)  The CIDR range is used to define the available IPv4/IPv6 private range for your subnets. You can create up to either 200 subnets, or up to the IP range you define at the VPC level.

When you go to create a subnet inside a VPC, you end up defining the subnet-level IP address space (ex: 10.0.0.0/24, for 251 available host IP addresses, since 5 of the additional usable ones are reserved for AWS networking dependencies). Each subnet you make gets its own subnet IPv4/IPv6 address space, which consumes the available space at the VPC-level CIDR range.  

`How do subnets play a role for resource connectivity?`: When you create Amazon EC2 instances, ECS tasks, EKS nodes or pods, some Lambda functions that might be configured for VPC access, database services like RDS or ElastiCache nodes, and other things like load balancing resources, a lot of these things end up being placed on a subnet. These resources consume the available IP addresses configured on that subnet, whether statically (where you set it yourself), or dynamically through DHCP (which is the default behavior for a lot of these services if you do not specify an IP address manually).

## Use Case - AWS Transit Gateway
AWS Transit Gateway acts as a virtual hub for the network. You will typically find a transit gateway deployed in a hub and spoke network topology. If you're unfamiliar with the hub and spoke network topology standard, go look it up. A lot of cloud networking infrastructure these days runs off some form of hub and spoke topology. You could argue with me against east-west traffic routing, if you're a very talented engineer/architect with 15+ years under your belt, and that's fine, I'll take the learning opportunity, but from the last few years I've been working in cloud platform network engineering, I can say from experience, that most large companies adopt the hub and spoke topology because it works for them - it gives them the scalability, and modularity they need, to successfully run their cloud networking platforms.

Okay, enough of the paragraph...so where does AWS transit gateway come into play here? Read below.

`Why use AWS Transit Gateway?`: The AWS transit gateway plays a vital role in a small/medium-sized network deployment that uses a hub and spoke topology. If you have a multitude of VPCs, and you need those VPCs to connect back to a centralized hub node, then an AWS transit gateway is your solution. The transit gateway allows you to attach your VPCs, using a single subnet out of its IP range. 

Once you attach the VPC to the transit gateway, you then create, or modify the route table associated to the VPC, to point either `0.0.0.0/0`, or specific network destinations, over the transit gateway as your target (or next hop). Here's an example screenshot showing that configuration below:
<img width="1504" height="623" alt="Screenshot 2026-12-09 at 2 22 04 PM" src="https://github.com/user-attachments/assets/2fb647e7-39d5-454c-9de1-d6992870106a" />
*In this lab, we are pointing all traffic headed to `10.0.0.0/8` towards the transit gateway, so that non-VPC local traffic in that IP range, goes over the TGW to reach its possible remote inter-VPC destinations.* 

`Okay, so what's the point?`: Without AWS Transit Gateway, you could hypothetically create AWS VPC peerings to connect your VPCs together, but that doesn't scale well at all, and **AWS VPC peerings are NOT transitive!** Why am I telling you that? Well, if you have VPC-A that wants to go to VPC-C, and you make a VPC peering between VPC-A and B, then B to C...guess what, my friend, those packets from VPC-A, are not gonna make it over to VPC-C over that kind of peering setup. AWS Transit Gateway solves that problem, since you're attaching all your spoke VPCs to the transit gateway. So, as long as you have routing properly configured, and you want this functionality, then all of your spoke VPCs should be able to communicate with each other, by traversing the transit gateway to get to their final destination.

## Scalability in the Hub/Spoke Architecture
As previously written, the hub and spoke architecture is the most widely used and adopted architecture, for cloud networking deployments. It is the catalyst that meets several important technical and business needs, hence its massive adoption. 

When you adopt the hub and spoke architecture for your cloud networking deployment, you give yourself a huge advantage for scale. To understand that reason, let's break it down into these things:

1. Your hub is the backbone network: Everything that privately connects to your virtual cloud networks will phone back to this central point for both north-south (LAN...or what I like to call "Cloud Area Network" to the Internet) and east-west traffic (traffic that goes between virtual networks).
2. Your spokes are modular: Every spoke in the topology is its own modular branch. You can keep increasing the size of each spoke segment as much as you want, and all traffic will keep routing back to the hub for interconnectivity (once again...long as you have properly configured routing).
3. Easy to build/destroy spokes: This design allows you to easily add as many spokes as you need to, while also allowing you to easily cut down on the spokes, without creating a huge blast radius in terms of causing an outage. If you create a new spoke, or destroy a spoke, you aren't impacting network connectivity for other spokes. That is, as long as you don't accidentally delete the hub networking resources...then you've got a much bigger problem.
4. Standardized routing logic: Since the hub and spoke topology is designed to steer traffic through the hub, your routing logic is standardized. Whenever you build a hub, you mirror the same traffic path as any other hub in the topology. The only difference is probably a few IP range adjustments and routing rule modifications, but most of the other key functions remain the same. This makes it much easier for not just network engineers, but also the rest of the technology team responsible for managing the AWS cloud footprint, since everyone knows that "this traffic is supposed to flow from this spoke, to the hub, so if my database is having trouble connecting to this web server, I should reach out to the network team and ask them to check their firewall."

## Recommended Deployment Options
Okay, here's my take on all of this from the practical perspective.

### Small/Medium Businesses on AWS
If you are a smaller shop, that has a small, or mid-sized footprint, then this architecture design might just work for you, with a little bit of tweaking to the technical design and configuration, to meet your specific business and technical needs:

1. NVAs & NGFWs: At bare minimum, you should adopt the use of Network Virtual Appliances (NVAs). An NVA is a type of network appliance you deploy in your cloud network, to perform more granular routing, and firewalling as well. That leads me into my second part of this recommendation - use Next Generation Firewalls (NGFWs). You can pair NGFW NVAs with AWS Transit Gateway and AWS Gateway Load Balancer (read AWS documentation for more info on that), inside of this hub and spoke network topology, to create a much more secure network footprint. AWS TGWs are not inherently secure by default. You have to design that security on your own. So, in this case, introducing NGFWs into the topology, will allow you to perform packet inspection, and do network and application-level filtering, to better protect your network and the traffic that goes in, out, and through your network.
2. Multi-region redundancy: If your business needs to be highly resilient to technical failures, and you need to avoid as much outages as you can, then I personally recommend looking at deploying an AWS TGW in at least two regions, alongside using those NGFW NVAs I mentioned in the first point. AWS allows you to do something called a cross-region transit gateway attachment, where you attach both TGWs together, to create cross-region network connectivity. Having a mirror copy of all the resources in the primary region, backed up to a secondary region, enables a redundant infrastructure stack that allows for business continuity, in the event of an AWS region-level outage impacting your resources.

This doesn't take into account VPN connectivity. If you've got site to site VPNs you need to support, you can integrate those VPNs into AWS transit gateway, by building AWS site to site VPN gateways on the AWS side, then creating a VPN gateway attachment to your transit gateway. In some other cases, you can also get away with this by building up those VPN tunnels on the NVAs themselves, provided you are using a dedicated public IP address associated with an outbound-facing network interface for the NVA. My recommendation is to use AWS-dependent VPN services over an NVA, simply because it reduces CPU overhead on the NVA (remember, the NVA is a Virtual Machine with its own RAM/CPU and Route Processors), which can significantly increase the performance of those VPN tunnels. Check AWS documentation to figure out a path that works for you in this case.

### Large/Enterprise Networks on AWS
If you're a larger company, looking at moving into AWS, then I personally recommend looking away from using AWS Transit Gateway, and instead, deploying something known as AWS Cloud WAN. This is the big boy version of AWS transit gateway, in that, it replaces mundane per-region routing and manual peering, with automated, centralized and policy-driven routing at the global scale, reducing your overall network footprint in terms of having to create tons of transit gateways per region. It acts as your command center for the entire global cloud network, all you have to do is get in the captain's seat.

# Deployment
To deploy these resources in your own AWS environment, you can take the code from the `terraform-code` folder and clone it to your local shell. Make sure to keep all of the code files in the same directory, so when you run `terraform`, it is able to cleanly read all the `.tf` files and you don't run into missing data errors. When looking at the resources in your AWS console, refer to the mermaid diagram to find everything. I tried to keep all of my naming consistent and easily readable, so if you can't find something specifically, try referencing the diagram.

# Testing & Validation
After deploying the Terraform code, you should be able to see the following resources in your AWS console.

## Verify AWS Resources Created
### VPC Resources
Here's the VPC resources you should be seeing.

#### VPCs
<img width="1346" height="718" alt="Screenshot 2026-12-09 at 3 19 59 PM" src="https://github.com/user-attachments/assets/3551c550-ae25-46ef-97ae-e35a11e0f38c" />

#### Subnets
<img width="1329" height="720" alt="Screenshot 2026-12-09 at 3 20 23 PM" src="https://github.com/user-attachments/assets/ab97ad1a-2bf6-43f1-a89d-1a525966afef" />

#### Route Tables
<img width="1273" height="291" alt="Screenshot 2026-12-09 at 3 43 13 PM" src="https://github.com/user-attachments/assets/241262e6-8be3-48cd-9dc0-0a61035f4c95" />

#### Security Groups
<img width="1354" height="556" alt="Screenshot 2026-12-09 at 3 22 01 PM" src="https://github.com/user-attachments/assets/5e2bd834-d054-4fbe-ad2f-97d0f45de06b" />

#### EC2 Instance Connect Endpoint
<img width="1321" height="581" alt="Screenshot 2026-12-09 at 3 22 34 PM" src="https://github.com/user-attachments/assets/e9ea9a1a-5fe9-4097-bbe5-d04bf2108c99" />

### Compute Resources
#### EC2 Instances
<img width="1081" height="317" alt="Screenshot 2026-12-09 at 3 23 40 PM" src="https://github.com/user-attachments/assets/6f78fbbd-130b-489b-b324-f206ae441292" />

## Testing Network Connectivity
As part of the lab, you can verify connectivity between the subnets in each spoke VPC, by accessing `SPOKE1-VM01` over SSH, through the AWS cloud shell. I designed the network to use an EC2 instance connect endpoint (EICE), which is used to connect to EC2 instances securely through the shell in the AWS console, without needing to go over the public internet.

### SSH into SPOKE1-VM01
Let's connect to the EC2 instance `SPOKE1-VM01` using SSH in the cloud shell. (Note: Make sure your region is set to `us-east-1` (Northern Virginia!) or else the SSH might not work. I have had issues with this in the past due to my region being set incorrectly in the AWS console.)

**Step 1:** Open the CloudShell tool in the AWS console.

<img width="1151" height="659" alt="Screenshot 2026-12-09 at 3 27 38 PM" src="https://github.com/user-attachments/assets/4f0688d9-a965-4b1f-ac92-42aca6d67b30" />

**Step 2:** Copy the EC2 instance ID of `SPOKE1-VM01`. You will need it for the command we're going to run in a moment.

<img width="1322" height="415" alt="Screenshot 2026-12-09 at 3 30 00 PM" src="https://github.com/user-attachments/assets/7bbb9ea9-32ea-4543-ac7c-9d1cbcfab7cb" />

**Step 3:** Use the `aws ec2-instance-connect ssh` command utility to connect using SSH. Format your command in this way:

```bash
aws ec2-instance-connect ssh --instance-id [instance id] --os-user ec2-user --connection-type eice
```

<img width="919" height="308" alt="Screenshot 2026-12-09 at 3 33 20 PM" src="https://github.com/user-attachments/assets/6006fcd3-934c-4ab5-9bb7-f48b983996dd" />

**Step 4:** When prompted, type `yes`:

<img width="772" height="238" alt="Screenshot 2026-12-09 at 3 34 03 PM" src="https://github.com/user-attachments/assets/696deda2-8497-4c29-b214-a85ea237777f" />

**Step 5:** You should now be connected into the EC2 instance.

<img width="619" height="314" alt="Screenshot 2026-12-09 at 3 34 31 PM" src="https://github.com/user-attachments/assets/6e5b5233-234f-4efa-aaaf-cde49105aaf6" />

### Pinging Other EC2 Instances
Now that we are SSH'ed into `SPOKE1-VM01`, we can now proceed with testing network connectivity. A couple of security groups were created to allow ICMP traffic on both VPCs. Try pinging the private IPv4 address of the other EC2 instances in the list, and see if they give you a response. (Note: press `CTRL + C` to cancel the command if you feel the replies are coming in endlessly.)

<img width="517" height="169" alt="Screenshot 2026-12-09 at 3 41 43 PM" src="https://github.com/user-attachments/assets/e2df6d4b-02af-4f2f-b6df-1ba5a44e0ec5" />

That is all there is to it for this. I hope you found looking into this repo enjoyable. I had fun doing this lab, and putting it all together. I hope it was educational to some, and I hope it gave others a sneek peak of what I bring to the table.

## Reminder: Clean Up Your Resources!!!
Make sure at the end of your review, that you clean up what was deployed in AWS, if you don't want to get billed!
Run the `terraform destroy` command as soon as you can. I am not responsible for anyone who leaves cloud resources active and are charged for it!
