import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:i4matrix_hr/core/theme/app_colors.dart';
import 'package:i4matrix_hr/core/theme/app_icons.dart';
import 'package:i4matrix_hr/ui/widgets/kit.dart';

/// Dashboard stat tiles must fit on a 360dp phone with large system text
/// (a fixed-aspect grid clipped them by 14px on a real device).
void main() {
  for (final scale in [1.0, 1.3, 1.6, 2.0]) {
    testWidgets('stat tiles fit at text ×$scale', (tester) async {
      tester.view.physicalSize = const Size(360, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(360, 1600),
              textScaler: TextScaler.linear(scale),
            ),
            child: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: TileGrid(
                  children: [
                    StatTile(
                      label: 'Employees',
                      value: '12',
                      color: AppColors.blue,
                      icon: AppIcons.people,
                      onTap: () {},
                    ),
                    StatTile(
                      label: 'Present',
                      value: '9',
                      caption: '2 late',
                      color: AppColors.green,
                      icon: AppIcons.approvals,
                      onTap: () {},
                    ),
                    StatTile(
                      label: 'Not in today',
                      value: '3',
                      caption: '1 absent',
                      color: AppColors.magenta,
                      icon: AppIcons.personOff,
                      onTap: () {},
                    ),
                    StatTile(
                      label: 'On leave',
                      value: '0',
                      color: AppColors.cyan,
                      icon: AppIcons.leave,
                      onTap: () {},
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      expect(find.text('Not in today'), findsOneWidget);
    });
  }
}
