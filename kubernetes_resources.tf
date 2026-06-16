data "aws_eks_cluster_auth" "this" {
  name = module.datarobot_infra.kubernetes_cluster_name
}

provider "kubectl" {
  host                   = module.datarobot_infra.kubernetes_cluster_endpoint
  cluster_ca_certificate = base64decode(module.datarobot_infra.kubernetes_cluster_certificate_authority_data)
  token                  = data.aws_eks_cluster_auth.this.token
  load_config_file       = false
}

provider "helm" {
  kubernetes = {
    host                   = module.datarobot_infra.kubernetes_cluster_endpoint
    cluster_ca_certificate = base64decode(module.datarobot_infra.kubernetes_cluster_certificate_authority_data)
    token                  = data.aws_eks_cluster_auth.this.token
  }
}

moved {
  from = kubectl_manifest.dr_namespace
  to = kubectl_manifest.ns_datarobot
}

resource "kubectl_manifest" "ns_datarobot" {
  yaml_body = <<-EOT
    apiVersion: v1
    kind: Namespace
    metadata:
      name: ${local.dr_namespace}
      labels:
        name: ${local.dr_namespace}
  EOT
}


################################################################################
# Network Policies
################################################################################

resource "kubectl_manifest" "netpol_coredns" {
  yaml_body = <<-EOT
    apiVersion: networking.k8s.io/v1
    kind: NetworkPolicy
    metadata:
      name: coredns
      namespace: kube-system
    spec:
      podSelector:
        matchLabels:
          k8s-app: kube-dns
      policyTypes:
      - Ingress
      - Egress
      ingress:
      - ports:
        - protocol: UDP
          port: 53
        - protocol: TCP
          port: 53
      egress:
      - to:
        - ipBlock:
            cidr: 172.20.0.1/32 # kube-apiserver
        ports:
        - protocol: TCP
          port: 443
      - to:
        - ipBlock:
            cidr: 169.254.169.253/32 # Link-local VPC resolver
        - ipBlock:
            cidr: ${cidrsubnet(module.datarobot_infra.vpc_cidr_block, 16, 2)} # 2nd IP of CIDR reserved for VPC resolver
        ports:
        - protocol: UDP
          port: 53
        - protocol: TCP
          port: 53
  EOT
}

resource "kubectl_manifest" "netpol_otel" {
  yaml_body = <<-EOT
    apiVersion: networking.k8s.io/v1
    kind: NetworkPolicy
    metadata:
      name: otel
      namespace: ${kubectl_manifest.ns_observability.name}
    spec:
      podSelector:
        matchLabels:
          app.kubernetes.io/name: opentelemetry-collector
          component: agent-collector
      policyTypes:
      - Ingress
      - Egress
      ingress:
      - ports:
        - protocol: TCP
          port: 4317 # otlp/gRPC
        - protocol: TCP
          port: 4318 # otlp/HTTP
      egress:
      - to: # Elasticsearch
        - ipBlock:
            cidr: 10.0.10.198/32
        - ipBlock:
            cidr: 10.0.11.133/32
        - ipBlock:
            cidr: 10.0.10.170/32
        ports:
        - protocol: TCP
          port: 9200
      - to: # DNS
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: kube-system
          podSelector:
            matchLabels:
              k8s-app: kube-dns
        ports:
        - protocol: UDP
          port: 53
        - protocol: TCP
          port: 53
      - to:
        - ipBlock:
            cidr: 172.20.0.1/32 # kube-apiserver
        ports:
        - protocol: TCP
          port: 443
  EOT
}

# catchall network policy until datarobot-prime policies are improved
resource "kubectl_manifest" "netpol_dr_catchall" {
  yaml_body = <<-EOT
    apiVersion: networking.k8s.io/v1
    kind: NetworkPolicy
    metadata:
      name: datarobot-catchall
      namespace: ${kubectl_manifest.ns_datarobot.name}
    spec:
      podSelector: {}
      policyTypes:
      - Egress
      egress:
      - to: # otel
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: ${kubectl_manifest.ns_observability.name}
          podSelector:
            matchLabels:
              app.kubernetes.io/name: opentelemetry-collector
              component: agent-collector
        ports:
        - protocol: TCP
          port: 4317 # otlp/gRPC
        - protocol: TCP
          port: 4318 # otlp/HTTP
      - to: # dns
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: kube-system
          podSelector:
            matchLabels:
              k8s-app: kube-dns
        ports:
        - port: 53
          protocol: TCP
        - port: 53
          protocol: UDP
      - ports:
        - port: 443
          protocol: TCP
        to: # HTTPS
        - ipBlock:
            cidr: 172.20.0.1/32 # kube-apiserver
        - ipBlock:
            cidr: ${module.datarobot_infra.vpc_cidr_block} # interface endpoints
%{ for cidr in data.aws_ec2_managed_prefix_list.s3.entries[*].cidr ~}
        - ipBlock:
            cidr: ${cidr} # s3 gateway endpoint
%{ endfor ~}
  EOT
}

# nbx-websockets netpol does not include any ingress in 11.1
resource "kubectl_manifest" "netpol_nbx_websockets_ingress" {
  yaml_body = <<-EOT
    apiVersion: networking.k8s.io/v1
    kind: NetworkPolicy
    metadata:
      name: nbx-websockets-ingress
      namespace: ${kubectl_manifest.ns_datarobot.name}
    spec:
      podSelector:
        matchLabels:
          app.kubernetes.io/component: nbx-websockets
      policyTypes:
      - Ingress
      ingress:
      - ports:
        - port: 8020
          protocol: TCP
  EOT
}

# cfx-session-port-proxy netpol is broken
resource "kubectl_manifest" "netpol_cfx_session_port_proxy_ingress" {
  yaml_body = <<-EOT
    apiVersion: networking.k8s.io/v1
    kind: NetworkPolicy
    metadata:
      name: cfx-session-port-proxy-ingress
      namespace: ${kubectl_manifest.ns_datarobot.name}
    spec:
      podSelector:
        matchLabels:
          app.kubernetes.io/component: cfx-session-port-proxy
      policyTypes:
      - Ingress
      ingress:
      - from:
        - ipBlock:
            cidr: 0.0.0.0/0
  EOT
}

# PPS special egress to allow Krane to get instance metadata info
resource "kubectl_manifest" "netpol_pps_imds_egress" {
  yaml_body = <<-EOT
    apiVersion: networking.k8s.io/v1
    kind: NetworkPolicy
    metadata:
      name: pps-imds-egress
      namespace: ${kubectl_manifest.ns_datarobot.name}
    spec:
      podSelector:
        matchLabels:
          app: dr
          role: prediction-server-pps-upload
      policyTypes:
      - Egress
      egress:
      - to:
        - ipBlock:
            cidr: 169.254.169.254/32 # Krane requres IAM Credential access (IMDSv2)
        ports:
        - port: 80
          protocol: TCP
  EOT
}


################################################################################
# CA trust bundle
################################################################################

locals {
  raw_cert_bundle = split("-----END CERTIFICATE-----", file("${path.module}/ca_cert_bundle.pem"))
  formatted_cert_bundle = [
    for c in local.raw_cert_bundle : "${trimspace(c)}\n-----END CERTIFICATE-----"
    if length(trimspace(c)) > 0
  ]
  full_cert_bundle = concat(
    [trimspace(module.private_ca.root_certificate)],
    local.formatted_cert_bundle
  )
}

resource "jks_trust_store" "trusted_ca_root_certificates" {
  certificates = local.full_cert_bundle
  password     = "changeit"
}

resource "kubectl_manifest" "cm_ca_cert_bundle" {
  yaml_body = yamlencode({
    apiVersion = "v1"
    kind       = "ConfigMap"
    metadata = {
      name      = "ca-cert-bundle"
      namespace = kubectl_manifest.ns_datarobot.name
    }
    binaryData = {
      jks_formatted = jks_trust_store.trusted_ca_root_certificates.jks
    }
    data = {
      pem_formatted = join("\n", local.full_cert_bundle)
    }
  })
}


################################################################################
# OTEL
################################################################################

moved {
  from = kubectl_manifest.observability_namespace
  to = kubectl_manifest.ns_observability
}

resource "kubectl_manifest" "ns_observability" {
  yaml_body = <<-EOT
    apiVersion: v1
    kind: Namespace
    metadata:
      name: observability
      labels:
        name: observability
  EOT
}

resource "kubectl_manifest" "ss_observability" {
  yaml_body = <<YAML
apiVersion: external-secrets.io/v1beta1
kind: SecretStore
metadata:
  name: external-secret-store
  namespace: ${kubectl_manifest.ns_observability.name}
spec:
  provider:
    aws:
      region: us-gov-west-1
      service: SecretsManager
YAML

  depends_on = [module.datarobot_infra] # need external-secrets to be installed
}

resource "kubectl_manifest" "es_elasticsearch_api_key" {
  yaml_body = <<YAML
apiVersion: external-secrets.io/v1beta1
kind: ExternalSecret
metadata:
  name: elasticsearch-api-key
  namespace: ${kubectl_manifest.ns_observability.name}
spec:
  refreshInterval: 1h
  dataFrom:
  - extract:
      key: /sts/${var.name}/elasticsearch-api-key
  secretStoreRef:
    name: ${kubectl_manifest.ss_observability.name}
    kind: SecretStore
  target:
    name: elasticsearch-api-key
    creationPolicy: Owner
YAML
}

resource "helm_release" "otel_collector" {
  name       = "opentelemetry-collector"
  namespace  = kubectl_manifest.ns_observability.name
  repository = "https://open-telemetry.github.io/opentelemetry-helm-charts"
  chart      = "opentelemetry-collector"

  create_namespace = true

  values = [
    templatefile("${path.module}/templates/otel_collector.tftpl", {
      registry_url = local.sts_mgmt_ecr
    })
  ]
}