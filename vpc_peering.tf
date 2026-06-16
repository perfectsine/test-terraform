resource "aws_vpc_peering_connection_accepter" "this" {
  for_each = var.vpc_peering_connections

  vpc_peering_connection_id = each.value.id
  auto_accept               = true

  tags = local.tags
}

resource "aws_route" "vpc_peering_private_subnets" {
  for_each = merge([
    for az_index in range(local.azs) : {
      for peer_key, peer_config in var.vpc_peering_connections : "${peer_key}-az${az_index}" => {
        route_table_id            = module.datarobot_infra.vpc_private_route_table_ids[az_index]
        destination_cidr_block    = peer_config.cidr
        vpc_peering_connection_id = peer_config.id
      }
    }
  ]...)

  route_table_id            = each.value.route_table_id
  destination_cidr_block    = each.value.destination_cidr_block
  vpc_peering_connection_id = each.value.vpc_peering_connection_id
}

resource "aws_route" "vpc_peering_intra_subnets" {
  for_each = var.vpc_peering_connections

  route_table_id            = module.datarobot_infra.vpc_intra_route_table_ids[0]
  destination_cidr_block    = each.value.cidr
  vpc_peering_connection_id = each.value.id
}