import 'package:flutter/material.dart';
import 'package:paklan/core/configs/theme/app_colors.dart';
import 'package:paklan/data/addresses/address_service.dart';

class AddressCard extends StatelessWidget {
  final UserAddress address;
  final bool selected;
  final VoidCallback? onTap;
  final Widget? trailing;
  const AddressCard({super.key, required this.address, this.selected = false, this.onTap, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      elevation: selected ? 4 : 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: selected ? AppColors.primaryButton : Colors.black12, width: selected ? 2 : 1),
      ),
      color: AppColors.secondBackground,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2, right: 12),
                child: Icon(
                  selected ? Icons.check_circle : Icons.location_on_outlined,
                  color: selected ? AppColors.primaryButton : Colors.black54,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Flexible(
                        child: Text(address.title,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      ),
                      if (address.isDefault) ...[
                        const SizedBox(width: 8),
                        const Chip(
                          label: Text('Principal', style: TextStyle(fontSize: 11)),
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ],
                    ]),
                    const SizedBox(height: 4),
                    Text(address.recipientName),
                    Text(address.streetLine),
                    Text(address.cityLine, style: const TextStyle(color: Colors.black54)),
                    Text('Tel. ${address.phone}', style: const TextStyle(color: Colors.black54)),
                    if (address.references.isNotEmpty)
                      Text(address.references, style: const TextStyle(color: Colors.black54, fontSize: 12)),
                  ],
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
        ),
      ),
    );
  }
}
