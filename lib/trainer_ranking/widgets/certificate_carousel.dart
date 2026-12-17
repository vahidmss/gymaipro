import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/trainer_ranking/models/certificate.dart';
import 'package:gymaipro/widgets/gymai_network_image.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class CertificateCarousel extends StatelessWidget {
  const CertificateCarousel({
    required this.title,
    required this.certificates,
    this.onCertificateTap,
    super.key,
  });

  final String title;
  final List<Certificate> certificates;
  final void Function(Certificate)? onCertificateTap;

  @override
  Widget build(BuildContext context) {
    if (certificates.isEmpty) {
      return const SizedBox.shrink();
    }
    final t = context.tokens;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: Text(
              title,
              style: GymTypography.bodyStrong.copyWith(color: t.textPrimary),
            ),
          ),
          SizedBox(
            height: 162,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: certificates.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final cert = certificates[index];
                return SizedBox(
                  width: 168,
                  child: _CertificateCard(
                    certificate: cert,
                    onTap: () => onCertificateTap?.call(cert),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CertificateCard extends StatelessWidget {
  const _CertificateCard({required this.certificate, this.onTap});

  final Certificate certificate;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final hasImage =
        certificate.certificateUrl != null &&
        certificate.certificateUrl!.isNotEmpty;

    final statusTone = switch (certificate.status) {
      CertificateStatus.approved => t.success,
      CertificateStatus.rejected => t.danger,
      _ => t.warning,
    };

    return Material(
      color: t.surface,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: t.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(13),
                  ),
                  child: ColoredBox(
                    color: t.neutralFill,
                    child: hasImage
                        ? GymaiNetworkImage(
                            imageUrl: certificate.certificateUrl!,
                            fit: BoxFit.cover,
                            errorWidget: Center(
                              child: Icon(
                                certificate.typeIcon,
                                color: t.textTertiary,
                                size: 28,
                              ),
                            ),
                          )
                        : Center(
                            child: Icon(
                              certificate.typeIcon,
                              color: t.textTertiary,
                              size: 28,
                            ),
                          ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      certificate.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GymTypography.metaStrong.copyWith(
                        color: t.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Icon(
                          certificate.status == CertificateStatus.approved
                              ? LucideIcons.circleCheck
                              : certificate.status == CertificateStatus.rejected
                              ? LucideIcons.circleX
                              : LucideIcons.clock,
                          size: 13,
                          color: statusTone.fg,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            certificate.statusDisplayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GymTypography.meta.copyWith(
                              color: statusTone.fg,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
