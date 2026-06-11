import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:assan_jewel/screens/subcriptions/subscription_management_screen.dart';

class SubscriptionLimitCard extends StatelessWidget {
  final String title;
  final int used;
  final int? allowed;

  const SubscriptionLimitCard({
    super.key,
    required this.title,
    required this.used,
    required this.allowed,
  });

  @override
  Widget build(BuildContext context) {
    final isUnlimited = allowed == null;
    final isLimitReached = !isUnlimited && used >= allowed!;

    final percentage = isUnlimited ? 0.0 : (used / allowed!).clamp(0.0, 1.0);

    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: isLimitReached
            ? Colors.red.withOpacity(0.05)
            : Colors.blue.withOpacity(0.05),
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: isLimitReached ? Colors.red : Colors.blue),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "$title Usage",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.sp),
              ),
              if (isUnlimited)
                const Text("Unlimited")
              else
                Text("$used / $allowed"),
            ],
          ),

          if (!isUnlimited) ...[
            SizedBox(height: 8.h),
            LinearProgressIndicator(
              value: percentage,
              backgroundColor: Colors.grey.shade300,
              valueColor: AlwaysStoppedAnimation<Color>(
                isLimitReached ? Colors.red : Colors.blue,
              ),
            ),
          ],

          if (isLimitReached) ...[
            SizedBox(height: 8.h),
            Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                          const SubscriptionManagementScreen(),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                child: const Text(
                  "Upgrade Plan",
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
