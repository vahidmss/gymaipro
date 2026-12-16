/// Named indices and sections for the Trainer Management Console.
/// Keep [students] and [requests] indices stable — notifications deep-link to them.
enum TrainerConsoleSection {
  overview,
  requests,
  checkIns,
  students,
  content,
  services,
  finance,
  channel,
  profile,
}

abstract final class TrainerDeskTabs {
  static const int students = 0;
  static const int requests = 1;
  static const int content = 2;
  static const int services = 3;
  static const int finance = 4;
  static const int activities = 5;
  static const int profile = 6;
  static const int overview = 7;
  static const int checkIns = 8;
  static const int channel = 9;

  static const int count = 10;
  static const int last = count - 1;

  static TrainerConsoleSection sectionForIndex(int? index) {
    return switch (index) {
      null => TrainerConsoleSection.overview,
      students => TrainerConsoleSection.students,
      requests => TrainerConsoleSection.requests,
      content => TrainerConsoleSection.content,
      services => TrainerConsoleSection.services,
      finance => TrainerConsoleSection.finance,
      activities => TrainerConsoleSection.overview,
      profile => TrainerConsoleSection.profile,
      overview => TrainerConsoleSection.overview,
      checkIns => TrainerConsoleSection.checkIns,
      channel => TrainerConsoleSection.channel,
      _ => TrainerConsoleSection.overview,
    };
  }

  static int indexForSection(TrainerConsoleSection section) {
    return switch (section) {
      TrainerConsoleSection.overview => overview,
      TrainerConsoleSection.students => students,
      TrainerConsoleSection.requests => requests,
      TrainerConsoleSection.checkIns => checkIns,
      TrainerConsoleSection.content => content,
      TrainerConsoleSection.services => services,
      TrainerConsoleSection.finance => finance,
      TrainerConsoleSection.channel => channel,
      TrainerConsoleSection.profile => profile,
    };
  }
}
