import 'package:flutter/widgets.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// The app's only icon set: Phosphor, regular weight, so every icon shares the
/// same line thickness and rounded corners. The `*Fill` variants are the same
/// glyphs filled in, used only for the selected tab in the bottom bars.
///
/// Use these instead of Material `Icons.*` so no other style creeps in.
abstract final class AppIcons {
  // Navigation
  static const IconData home = PhosphorIconsRegular.house;
  static const IconData homeFill = PhosphorIconsFill.house;
  static const IconData dashboard = PhosphorIconsRegular.squaresFour;
  static const IconData dashboardFill = PhosphorIconsFill.squaresFour;
  static const IconData people = PhosphorIconsRegular.usersThree;
  static const IconData peopleFill = PhosphorIconsFill.usersThree;
  static const IconData attendance = PhosphorIconsRegular.clipboardText;
  static const IconData attendanceFill = PhosphorIconsFill.clipboardText;
  static const IconData calendar = PhosphorIconsRegular.calendarDots;
  static const IconData calendarFill = PhosphorIconsFill.calendarDots;
  static const IconData leave = PhosphorIconsRegular.umbrella;
  static const IconData leaveFill = PhosphorIconsFill.umbrella;
  static const IconData payroll = PhosphorIconsRegular.wallet;
  static const IconData payrollFill = PhosphorIconsFill.wallet;
  static const IconData payslip = PhosphorIconsRegular.receipt;
  static const IconData payslipFill = PhosphorIconsFill.receipt;
  static const IconData person = PhosphorIconsRegular.user;
  static const IconData personFill = PhosphorIconsFill.user;
  static const IconData more = PhosphorIconsRegular.dotsNine;
  static const IconData settings = PhosphorIconsRegular.slidersHorizontal;
  static const IconData directory = PhosphorIconsRegular.addressBook;
  static const IconData menu = PhosphorIconsRegular.list;
  static const IconData bell = PhosphorIconsRegular.bell;
  static const IconData chat = PhosphorIconsRegular.chatsCircle;
  static const IconData camera = PhosphorIconsRegular.camera;
  static const IconData gallery = PhosphorIconsRegular.images;

  // Arrows & controls
  static const IconData back = PhosphorIconsRegular.arrowLeft;
  static const IconData forward = PhosphorIconsRegular.arrowRight;
  static const IconData chevronLeft = PhosphorIconsRegular.caretLeft;
  static const IconData chevronRight = PhosphorIconsRegular.caretRight;
  static const IconData dropdown = PhosphorIconsRegular.caretDown;
  static const IconData add = PhosphorIconsRegular.plus;
  static const IconData minus = PhosphorIconsRegular.minus;
  static const IconData close = PhosphorIconsRegular.x;
  static const IconData check = PhosphorIconsRegular.check;
  static const IconData edit = PhosphorIconsRegular.pencilSimple;
  static const IconData delete = PhosphorIconsRegular.trash;
  static const IconData save = PhosphorIconsRegular.floppyDisk;
  static const IconData send = PhosphorIconsRegular.paperPlaneTilt;
  static const IconData refresh = PhosphorIconsRegular.arrowClockwise;
  static const IconData search = PhosphorIconsRegular.magnifyingGlass;
  static const IconData noResults = PhosphorIconsRegular.magnifyingGlassMinus;
  static const IconData show = PhosphorIconsRegular.eye;
  static const IconData hide = PhosphorIconsRegular.eyeSlash;

  // Account & security
  static const IconData email = PhosphorIconsRegular.envelopeSimple;
  static const IconData phone = PhosphorIconsRegular.deviceMobile;
  static const IconData lock = PhosphorIconsRegular.lockSimple;
  static const IconData resetPassword = PhosphorIconsRegular.key;
  static const IconData security = PhosphorIconsRegular.shieldCheck;
  static const IconData verified = PhosphorIconsRegular.sealCheck;
  static const IconData admin = PhosphorIconsRegular.userGear;
  static const IconData addPerson = PhosphorIconsRegular.userPlus;
  static const IconData personOff = PhosphorIconsRegular.userMinus;
  static const IconData approvals = PhosphorIconsRegular.userCheck;
  static const IconData badge = PhosphorIconsRegular.identificationBadge;
  static const IconData employeeCode = PhosphorIconsRegular.hash;
  static const IconData department = PhosphorIconsRegular.buildings;
  static const IconData signIn = PhosphorIconsRegular.signIn;
  static const IconData signOut = PhosphorIconsRegular.signOut;

  // Attendance & time
  static const IconData checkIn = PhosphorIconsRegular.fingerprint;
  static const IconData time = PhosphorIconsRegular.clock;
  static const IconData worked = PhosphorIconsRegular.timer;
  static const IconData overtime = PhosphorIconsRegular.lightning;
  static const IconData pending = PhosphorIconsRegular.hourglassMedium;
  static const IconData history = PhosphorIconsRegular.clockCounterClockwise;
  static const IconData date = PhosphorIconsRegular.calendarBlank;
  static const IconData dateCheck = PhosphorIconsRegular.calendarCheck;
  static const IconData holiday = PhosphorIconsRegular.confetti;
  static const IconData weekend = PhosphorIconsRegular.couch;

  // Leave types
  static const IconData annualLeave = PhosphorIconsRegular.airplaneTilt;
  static const IconData casualLeave = PhosphorIconsRegular.sun;
  static const IconData sickLeave = PhosphorIconsRegular.firstAid;
  static const IconData unpaidLeave = PhosphorIconsRegular.moneyWavy;

  // Pay
  static const IconData salary = PhosphorIconsRegular.money;
  static const IconData allowance = PhosphorIconsRegular.handCoins;
  static const IconData bonus = PhosphorIconsRegular.gift;
  static const IconData deduction = PhosphorIconsRegular.minusCircle;
  static const IconData calculate = PhosphorIconsRegular.calculator;
  static const IconData trendUp = PhosphorIconsRegular.trendUp;

  // Status
  static const IconData success = PhosphorIconsRegular.checkCircle;
  static const IconData absent = PhosphorIconsRegular.xCircle;
  static const IconData rejected = PhosphorIconsRegular.prohibit;
  static const IconData cancelled = PhosphorIconsRegular.arrowUUpLeft;
  static const IconData inactive = PhosphorIconsRegular.pauseCircle;
  static const IconData activate = PhosphorIconsRegular.playCircle;
  static const IconData draft = PhosphorIconsRegular.notePencil;
  static const IconData notRun = PhosphorIconsRegular.circleDashed;
  static const IconData upcoming = PhosphorIconsRegular.dotsThree;
  static const IconData error = PhosphorIconsRegular.warningCircle;
  static const IconData info = PhosphorIconsRegular.info;
  static const IconData offline = PhosphorIconsRegular.cloudSlash;
  static const IconData inbox = PhosphorIconsRegular.tray;

  // Content & Online Work
  static const IconData announcement = PhosphorIconsRegular.megaphone;
  static const IconData note = PhosphorIconsRegular.note;
  static const IconData title = PhosphorIconsRegular.textT;
  static const IconData video = PhosphorIconsRegular.videoCamera;
  static const IconData videoFill = PhosphorIconsFill.videoCamera;
  static const IconData image = PhosphorIconsRegular.image;
  static const IconData upload = PhosphorIconsRegular.uploadSimple;
  static const IconData tasks = PhosphorIconsRegular.checkSquare;
  static const IconData link = PhosphorIconsRegular.link;
  static const IconData warning = PhosphorIconsRegular.warning;
}
