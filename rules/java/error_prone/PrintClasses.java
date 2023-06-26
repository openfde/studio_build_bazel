import com.google.errorprone.scanner.BuiltInCheckerSuppliers;
import com.google.errorprone.BugCheckerInfo;

public class PrintClasses {
  public static void main(String[] args) {
    System.out.println("DISABLED_CHECKS");
    for (BugCheckerInfo info : BuiltInCheckerSuppliers.DISABLED_CHECKS) {
      System.out.println(info.canonicalName());
    }

    System.out.println("ENABLED_ERRORS");
    for (BugCheckerInfo info : BuiltInCheckerSuppliers.ENABLED_ERRORS) {
      System.out.println(info.canonicalName());
    }

    System.out.println("ENABLED_WARNINGS");
    for (BugCheckerInfo info : BuiltInCheckerSuppliers.ENABLED_WARNINGS) {
      System.out.println(info.canonicalName());
    }
  }
}
