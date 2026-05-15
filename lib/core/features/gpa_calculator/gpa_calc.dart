import "package:bis_alazhar/app/theme.dart";
import "package:bis_alazhar/core/utils/app_responsive.dart";
import "package:bis_alazhar/app/widgets/aurora_background.dart";
import "package:flutter/material.dart";

/// نموذج البيانات للمادة الدراسية
class Course {
  String name;
  double score;
  int hours;

  Course({this.name = "", this.score = 0, this.hours = 0});

  double get points => GradeScale.pointsFor(score);

  double get qualityPoints => points * hours;
}

class GradeScale {
  const GradeScale._();

  static const List<_GradeBand> bands = [
    _GradeBand(minScore: 97, letter: "A+", points: 4.0),
    _GradeBand(minScore: 93, letter: "A", points: 4.0),
    _GradeBand(minScore: 89, letter: "A-", points: 3.7),
    _GradeBand(minScore: 84, letter: "B+", points: 3.3),
    _GradeBand(minScore: 80, letter: "B", points: 3.0),
    _GradeBand(minScore: 76, letter: "B-", points: 2.7),
    _GradeBand(minScore: 73, letter: "C+", points: 2.3),
    _GradeBand(minScore: 70, letter: "C", points: 2.0),
    _GradeBand(minScore: 67, letter: "C-", points: 1.7),
    _GradeBand(minScore: 64, letter: "D+", points: 1.3),
    _GradeBand(minScore: 60, letter: "D", points: 1.0),
    _GradeBand(minScore: 0, letter: "F", points: 0.0),
  ];

  static _GradeBand bandFor(double score) {
    final normalizedScore = score.clamp(0, 100).toDouble();
    return bands.firstWhere((band) => normalizedScore >= band.minScore);
  }

  static double pointsFor(double score) => bandFor(score).points;

  static String letterFor(double score) => bandFor(score).letter;
}

class _GradeBand {
  const _GradeBand({
    required this.minScore,
    required this.letter,
    required this.points,
  });

  final double minScore;
  final String letter;
  final double points;
}

class GpaCalculatorScreen extends StatefulWidget {
  const GpaCalculatorScreen({super.key});

  @override
  State<GpaCalculatorScreen> createState() => _GpaCalculatorScreenState();
}

class _GpaCalculatorScreenState extends State<GpaCalculatorScreen> {
  final List<Course> _courses = [Course()];
  final GlobalKey<AnimatedListState> _listKey = GlobalKey<AnimatedListState>();

  double _totalGpa = 0.0;
  int _totalHours = 0;
  double _totalPoints = 0.0;

  /// إضافة مادة جديدة
  void _addCourse() {
    setState(() {
      _courses.add(Course());
      _listKey.currentState?.insertItem(_courses.length - 1);
    });
  }

  /// حذف مادة
  void _removeCourse(int index) {
    if (_courses.length <= 1) {
      _courses[index] = Course();
      setState(() {});
      return;
    }

    final removedItem = _courses[index];
    _listKey.currentState?.removeItem(
      index,
      (context, animation) => _buildCourseItem(removedItem, index, animation),
    );
    setState(() {
      _courses.removeAt(index);
    });
  }

  /// حساب المعدل
  void _calculateGpa() {
    // إغلاق لوحة المفاتيح
    FocusScope.of(context).unfocus();

    if (_courses.isEmpty) {
      _showError("يرجى إضافة مواد أولاً");
      return;
    }

    double totalQualityPoints = 0;
    int totalHours = 0;

    for (var course in _courses) {
      if (course.hours < 1) {
        _showError(
          "عدد الساعات يجب أن يكون 1 على الأقل للمادة: ${course.name}",
        );
        return;
      }
      totalQualityPoints += course.qualityPoints;
      totalHours += course.hours;
    }

    setState(() {
      _totalHours = totalHours;
      _totalPoints = totalQualityPoints;
      _totalGpa = totalHours > 0 ? totalQualityPoints / totalHours : 0.0;
    });

    if (totalHours == 0) {
      _showError("إجمالي الساعات لا يمكن أن يكون صفراً");
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          textAlign: TextAlign.right,
          style: const TextStyle(fontFamily: 'Cairo'),
        ),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isKeyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        extendBodyBehindAppBar: true,
        resizeToAvoidBottomInset: true,
        appBar: AppBar(
          title: const Text("حاسبة المعدل GPA"),
        ),
        body: AuroraBackground(
          child: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: AnimatedList(
                    key: _listKey,
                    initialItemCount: _courses.length,
                    padding: AppResponsive.pageInsets(
                      context,
                      top: 12,
                      bottom: 12,
                    ),
                    itemBuilder: (context, index, animation) {
                      return _buildCourseItem(
                        _courses[index],
                        index,
                        animation,
                      );
                    },
                  ),
                ),
                _buildBottomActions(),
                if (!isKeyboardOpen) _buildResultsCard(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCourseItem(
    Course course,
    int index,
    Animation<double> animation,
  ) {
    final cardPadding = context.rs(12, min: 8, max: 16);
    return SizeTransition(
      sizeFactor: animation,
      child: Card(
        margin: EdgeInsets.only(bottom: context.rs(12, min: 8, max: 16)),
        child: Padding(
          padding: EdgeInsets.all(cardPadding),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: _buildTextField(
                      label: "اسم المادة (اختياري)",
                      hint: "مثال: البرمجة",
                      initialValue: course.name,
                      onChanged: (v) => course.name = v,
                    ),
                  ),
                  SizedBox(width: context.rs(8, min: 4, max: 12)),
                  IconButton(
                    onPressed: () => _removeCourse(index),
                    icon: Icon(
                      Icons.delete_outline,
                      color: Colors.redAccent,
                      size: context.rs(24, min: 20, max: 28),
                    ),
                  ),
                ],
              ),
              SizedBox(height: context.rs(12, min: 8, max: 16)),
              Row(
                children: [
                  Expanded(
                    child: _buildTextField(
                      label: "الدرجة (من 100)",
                      hint: "0 - 100",
                      initialValue: course.score == 0
                          ? ""
                          : course.score.toString(),
                      keyboardType: TextInputType.number,
                      onChanged: (v) {
                        double val = double.tryParse(v) ?? 0;
                        if (val > 100) val = 100;
                        if (val < 0) val = 0;
                        course.score = val;
                      },
                    ),
                  ),
                  SizedBox(width: context.rs(12, min: 8, max: 16)),
                  Expanded(
                    child: _buildTextField(
                      label: "عدد الساعات",
                      hint: "مثال: 3",
                      initialValue: course.hours == 0
                          ? ""
                          : course.hours.toString(),
                      keyboardType: TextInputType.number,
                      onChanged: (v) {
                        int val = int.tryParse(v) ?? 0;
                        if (val < 0) val = 0;
                        course.hours = val;
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required String label,
    required String hint,
    String? initialValue,
    TextInputType? keyboardType,
    required Function(String) onChanged,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: context.sp(12, min: 10, max: 14),
            fontWeight: FontWeight.bold,
            color: colorScheme.onSurface.withAlpha(180),
          ),
        ),
        SizedBox(height: context.rs(4, min: 2, max: 6)),
        TextFormField(
          initialValue: initialValue,
          onChanged: onChanged,
          keyboardType: keyboardType,
          style: TextStyle(
            color: colorScheme.onSurface,
            fontSize: context.sp(14, min: 12, max: 16),
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: colorScheme.onSurface.withAlpha(100)),
            isDense: true,
            contentPadding: EdgeInsets.symmetric(
              horizontal: context.rs(12, min: 8, max: 16),
              vertical: context.rs(10, min: 6, max: 14),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBottomActions() {
    return Padding(
      padding: AppResponsive.pageInsets(context, top: 8, bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _addCourse,
              icon: Icon(Icons.add, size: context.rs(20, min: 18, max: 24)),
              label: Text(
                "إضافة مادة",
                style: TextStyle(fontSize: context.sp(14, min: 12, max: 16)),
              ),
              style: OutlinedButton.styleFrom(
                padding: EdgeInsets.symmetric(
                  vertical: context.rs(12, min: 8, max: 16),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          SizedBox(width: context.rs(12, min: 8, max: 16)),
          Expanded(
            child: FilledButton.icon(
              onPressed: _calculateGpa,
              icon: Icon(
                Icons.calculate_rounded,
                size: context.rs(20, min: 18, max: 24),
              ),
              label: Text(
                "احسب المعدل",
                style: TextStyle(fontSize: context.sp(14, min: 12, max: 16)),
              ),
              style: FilledButton.styleFrom(
                padding: EdgeInsets.symmetric(
                  vertical: context.rs(12, min: 8, max: 16),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultsCard() {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(context.rs(20, min: 16, max: 24)),
      decoration: BoxDecoration(
        color: colorScheme.surface.withAlpha(isDark ? 240 : 255),
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(context.rs(30, min: 24, max: 36)),
          topRight: Radius.circular(context.rs(30, min: 24, max: 36)),
        ),
        border: Border.all(color: colorScheme.onSurface.withAlpha(20)),
        boxShadow: isDark ? [] : [
          BoxShadow(
            color: Colors.black.withAlpha(20),
            blurRadius: 15,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildResultItem("إجمالي الساعات", _totalHours.toString()),
              _buildResultItem(
                "إجمالي النقاط",
                _totalPoints.toStringAsFixed(1),
              ),
            ],
          ),
          SizedBox(height: context.rs(16, min: 12, max: 20)),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: context.rs(40, min: 30, max: 50),
              vertical: context.rs(12, min: 8, max: 16),
            ),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [colorScheme.primary, colorScheme.secondary],
              ),
              borderRadius: BorderRadius.circular(
                context.rs(20, min: 16, max: 24),
              ),
              boxShadow: [
                BoxShadow(
                  color: colorScheme.primary.withAlpha(100),
                  blurRadius: context.rs(15, min: 10, max: 20),
                  offset: Offset(0, context.rs(5, min: 3, max: 7)),
                ),
              ],
            ),
            child: Column(
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(text: "المعدل التراكمي "),
                      TextSpan(
                        text: "GPA",
                        style: const TextStyle(color: Colors.white),
                      ),
                    ],
                  ),
                  textDirection: TextDirection.rtl,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                Text(
                  _totalGpa.toStringAsFixed(2),
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: context.sp(32, min: 28, max: 38),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultItem(String label, String value) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            color: colorScheme.onSurface.withAlpha(150),
            fontSize: context.sp(12, min: 10, max: 14),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: colorScheme.onSurface,
            fontWeight: FontWeight.bold,
            fontSize: context.sp(18, min: 16, max: 22),
          ),
        ),
      ],
    );
  }
}
