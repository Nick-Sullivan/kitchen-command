import 'package:cooking_app/recipes/step_times.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  void check(String step, List<Duration> times) =>
      test(step, () => expect(findStepTimes(step), times));
  Duration min(int m) => Duration(minutes: m);
  Duration sec(int s) => Duration(seconds: s);

  group('single times', () {
    check('Bake for 30 minutes.', [min(30)]);
    check('Simmer 5 mins, stirring.', [min(5)]);
    check('Cook 10 min.', [min(10)]);
    check('Toast for 45 seconds.', [sec(45)]);
    check('Give it a 30-minute rest.', [min(30)]);
    check('Braise for 2 hrs.', [min(120)]);
    check('Cook for five minutes.', [min(5)]);
    check('Chill for 24 hours.', [min(1440)]);
  });

  group('fractions', () {
    check('Roast 1 1/2 hours.', [min(90)]);
    check('Roast 1-1/2 hours.', [min(90)]);
    check('Roast 1½ hours.', [min(90)]);
    check('Roast 1.5 hours.', [min(90)]);
    check('Rest for ½ hour.', [min(30)]);
    check('Rest for 1/2 an hour.', [min(30)]);
    check('Rest for an hour.', [min(60)]);
    check('Rest for half an hour.', [min(30)]);
    check('Rest for a half hour.', [min(30)]);
    check('Rest for an hour and a half.', [min(90)]);
    check('Rest for 2 and a half hours.', [min(150)]);
  });

  group('two units are one time', () {
    check('Bake 1 hour and 15 minutes.', [min(75)]);
    check('Bake 1 hour, 15 minutes.', [min(75)]);
    check('Bake 1 hr 15 min.', [min(75)]);
    check('Boil 1 minute 30 seconds.', [sec(90)]);
  });

  group('ranges use the shorter time', () {
    check('Bake for 25 to 30 minutes.', [min(25)]);
    check('Bake 25-30 minutes.', [min(25)]);
    check('Bake 25–30 minutes.', [min(25)]);
    check('Fry 4 or 5 minutes.', [min(4)]);
    check('Make a 2- to 3-minute caramel.', [min(2)]);
    check('Simmer 1 to 1 1/2 hours.', [min(60)]);
    check('Simmer 1/4-1/2 hour.', [min(15)]);
    check('Simmer 30 minutes to 1 hour.', [min(30)]);
    check('Chill 30 minutes or up to 2 hours.', [min(30)]);
    check('Bake 1 hour to 1 hour 15 minutes.', [min(60)]);
  });

  group('several times', () {
    check('Boil 10 minutes, then rest 5 minutes.', [min(10), min(5)]);
    check('Fry 3 minutes, flip, and fry 3 minutes more.', [min(3)]);
    check('Bake at 350 degrees for 20 minutes.', [min(20)]);
  });

  group('named after what the time is for', () {
    void names(String step, List<String> names) => test(
      step,
      () => expect(findStepTimers(step).map((t) => t.name), names),
    );
    names('Bake for 25 mins', ['Bake']);
    names('Boil 10 minutes, then rest 5 minutes.', ['Boil', 'Rest']);
    names('Heat the oil, add onions and fry 5 minutes.', ['Fry']);
    names('Stir-fry for 3 minutes.', ['Stir-fry']);
    names('Give it a 30-minute rest.', ['Rest']);
    names('Leave for 10 minutes.', ['This step']);
  });

  group('a method and its time becomes what to do', () {
    void starts(String step, String start) =>
        test(step, () => expect(startOfStep(step), start));
    starts('Bake for 25 mins', 'Put in the oven');
    starts('bake 25-30 minutes.', 'Put in the oven');
    starts('Roast at 180C for 1 hour', 'Put in the oven at 180C');
    starts('Steam for 4 mins', 'Start steaming');
    starts('Rest 5 minutes.', 'Leave to rest');
    for (final step in [
      'Add the chicken and simmer for 10 minutes.',
      'Bake for 25 mins, turning once.',
      'Boil 10 minutes, then rest 5 minutes.',
      'Bake until golden.',
    ]) {
      starts(step, step);
    }
  });

  group('not times', () {
    check('Heat the oven to 350 degrees.', []);
    check('Add 2 cups of stock.', []);
    check('Keeps for 3 days.', []);
    check('Chill overnight.', []);
    check('Cook a few minutes.', []);
    check('Chill for 48 hours.', []);
    check('Cook 0 minutes.', []);
    check('Add a second egg.', []);
    check('Wait three quarters of an hour.', []);
    check('Use 2 hams and 3 minced shallots.', []);
  });
}
