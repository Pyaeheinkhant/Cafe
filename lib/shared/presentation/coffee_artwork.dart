import 'package:flutter/material.dart';

/// Local illustration: works offline and stays sharp at every screen density.
class CoffeeArtwork extends StatelessWidget {
  const CoffeeArtwork({super.key});
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'A freshly brewed cup of coffee',
    image: true,
    child: ExcludeSemantics(
      child: SizedBox(
        height: 160,
        width: 220,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 154,
              height: 154,
              decoration: const BoxDecoration(
                color: Color(0xff2c5846),
                shape: BoxShape.circle,
              ),
            ),
            Positioned(
              bottom: 9,
              child: Container(
                width: 156,
                height: 18,
                decoration: BoxDecoration(
                  color: const Color(0xff0b3026),
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
            ),
            Transform.rotate(
              angle: -.13,
              child: Container(
                width: 100,
                height: 124,
                decoration: BoxDecoration(
                  color: const Color(0xfff1e9d6),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      height: 8,
                      width: 110,
                      decoration: BoxDecoration(
                        color: const Color(0xffd5c7aa),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      width: 100,
                      height: 52,
                      color: const Color(0xff628567),
                      child: const Icon(
                        Icons.local_cafe_rounded,
                        color: Colors.white,
                        size: 32,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
            const Positioned(
              top: 6,
              right: 27,
              child: Icon(
                Icons.auto_awesome,
                size: 24,
                color: Color(0xffdcc393),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
