import "package:flutter/material.dart";

class UserAvatar extends StatelessWidget {
  final String? imageUrl;
  final double size;
  final String? initials;
  final IconData fallbackIcon;
  final Color backgroundColor;
  final Color borderColor;
  final double borderWidth;
  final Color initialsColor;
  final double iconSize;

  const UserAvatar({
    super.key,
    this.imageUrl,
    required this.size,
    this.initials,
    this.fallbackIcon = Icons.person_rounded,
    this.backgroundColor = const Color(0xFF1A294A),
    this.borderColor = Colors.transparent,
    this.borderWidth = 0,
    this.initialsColor = Colors.white,
    this.iconSize = 22,
  });

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim();
    final showImage = url != null && url.isNotEmpty;
    final fallback = initials != null && initials!.trim().isNotEmpty
        ? Text(
            initials!,
            style: TextStyle(
              color: initialsColor,
              fontWeight: FontWeight.w700,
            ),
          )
        : Icon(
            fallbackIcon,
            color: initialsColor,
            size: iconSize,
          );

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: backgroundColor,
        border: borderWidth > 0 ? Border.all(color: borderColor, width: borderWidth) : null,
      ),
      child: ClipOval(
        child: showImage
            ? Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Center(child: fallback),
              )
            : Center(child: fallback),
      ),
    );
  }
}
