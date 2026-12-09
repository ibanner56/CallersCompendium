package org.callerscompendium.tools;

import com.healthmarketscience.jackcess.ColumnBuilder;
import com.healthmarketscience.jackcess.DataType;
import com.healthmarketscience.jackcess.Database;
import com.healthmarketscience.jackcess.DatabaseBuilder;
import com.healthmarketscience.jackcess.Table;
import com.healthmarketscience.jackcess.TableBuilder;
import java.io.File;
import java.io.IOException;
import java.nio.file.Files;

/**
 * Writes a small Microsoft Access database shaped like Dance Organiser's
 * {@code DanceOrg.mdb}, for the app's import tests (#2806).
 *
 * <p>Every value is synthetic: invented titles, people and collections, and
 * {@code example.com} links. No real Dance Organiser database was used, or may
 * be: the one in Dance Organiser's installer holds its author's notes about
 * named people, and a caller's own holds their private data. The table and
 * column shapes follow the issue's survey of the installer's database (shapes
 * only).
 *
 * <p>It also writes an Access database with no {@code Dances} table, which
 * the import must refuse as not Dance Organiser's.
 *
 * <p>Run by hand from this folder ({@code mvn -q compile exec:java}); see
 * README.md. The output folder is the only argument, defaulting to the one
 * the app's tests read.
 */
public final class GenerateDanceOrganiserFixture {
  private GenerateDanceOrganiserFixture() {}

  /** Dance Organiser's instructions: RTF, a heading line, then phrase lines. */
  private static String rtf(String... lines) {
    StringBuilder body = new StringBuilder();
    for (String line : lines) {
      body.append(line).append("\\par\r\n");
    }
    return "{\\rtf1\\ansi\\ansicpg1252\\deff0{\\fonttbl{\\f0\\fnil\\fcharset0 Arial;}}\r\n"
        + "\\viewkind4\\uc1\\pard\\fs24 "
        + body
        + "}";
  }

  public static void main(String[] args) throws IOException {
    File dir = new File(args.length > 0 ? args[0] : "../../app/test/fixtures/dance_organiser");
    dir.mkdirs();
    File out = new File(dir, "synthetic_danceorg.mdb");
    Files.deleteIfExists(out.toPath());

    try (Database db = DatabaseBuilder.create(Database.FileFormat.V2000, out)) {
      Table dances =
          new TableBuilder("Dances")
              .addColumn(text("Format", 16))
              .addColumn(text("Style", 18))
              .addColumn(text("Title", 40))
              .addColumn(text("Rhythm", 10))
              .addColumn(text("Author", 26))
              .addColumn(new ColumnBuilder("Lvl", DataType.INT))
              .addColumn(new ColumnBuilder("Called", DataType.INT))
              .addColumn(text("Collection", 32))
              .addColumn(text("KeySig", 5))
              .addColumn(new ColumnBuilder("Callit", DataType.BOOLEAN))
              .addColumn(new ColumnBuilder("OwnTune", DataType.BOOLEAN))
              .addColumn(text("Popular", 1))
              .addColumn(text("SwingP", 1))
              .addColumn(text("Energy", 1))
              .addColumn(text("SwingN", 1))
              .addColumn(new ColumnBuilder("Tempo", DataType.INT))
              .addColumn(text("Timing", 5))
              .addColumn(text("Barnes", 20))
              .addColumn(new ColumnBuilder("Printed", DataType.BOOLEAN))
              .addColumn(text("CD", 1))
              .addColumn(text("DFilter", 1))
              .addColumn(new ColumnBuilder("Music", DataType.MEMO))
              .addColumn(new ColumnBuilder("Notes", DataType.MEMO))
              .addColumn(new ColumnBuilder("Instructions", DataType.MEMO))
              .addColumn(new ColumnBuilder("Footer", DataType.MEMO))
              .toTable(db);

      // Format, Style, Title, Rhythm, Author, Lvl, Called, Collection, KeySig,
      // Callit, OwnTune, Popular, SwingP, Energy, SwingN, Tempo, Timing,
      // Barnes, Printed, CD, DFilter, Music, Notes, Instructions, Footer.
      dances.addRow(
          "Longways duple", "American", "Example Phoenix, The", "Reel",
          "Ann Example", 5, 12, "Sample Contras, 1999", "G",
          true, false, "Y", "8", "3", "8", 120, "", "", false, "", "",
          "Own tune",
          "Link=\"https://example.com/dances/phoenix.htm\" Teach the ending slowly.",
          rtf(
              "Longways duple\\tab Own tune",
              "",
              "\\b A1\\b0 :\\tab Circle left \\'be. Pass through.",
              "\\b A2\\b0 :\\tab Neighbour balance and swing.",
              "\\b B1\\b0 :\\tab Long lines forward and back.",
              "\\b B2\\b0 :\\tab Partner balance and swing."),
          "Ann Example, 1999");
      dances.addRow(
          "Square", "American", "Example Square", "Reel",
          "Bob Sample", 4, 3, "", "",
          true, false, "", "", "", "", null, "", "", false, "", "",
          "", "", rtf("Square", "", "\\b A1\\b0 :\\tab Circle left."), "");
      dances.addRow(
          "Longways duple", "Playford", "Example Playford Air", "Jig",
          "Traditional", 6, 0, "Sample Book", "D",
          false, true, "", "", "", "", null, "", "Barnes 1", true, "", "",
          "Sample Air", "", rtf("\\b A1\\b0 :\\tab Partners set and turn single."), "");
      dances.addRow(
          "Sicilian Circle", "General", "Example Ceilidh", "Reel",
          "Cara Example", 2, 7, "", "",
          true, false, "", "", "", "", null, "10", "", false, "", "",
          "", "", null, "");
      dances.addRow(
          "3 Couples", "Scottish", "Example Strathspey", "Strathspey",
          "", 7, 0, "", "",
          false, false, "", "", "", "", null, "", "", false, "", "",
          "", "", null, "");
      dances.addRow(
          "Becket", "American", "Example Unread", "Reel",
          "Dee Example", 5, 1, "", "",
          false, false, "", "", "", "", null, "", "", false, "", "",
          "", "https://example.org/unread", rtf("\\b A1\\b0 :\\tab Zigzag the flibbertigibbet."),
          "");
    }
    System.out.println("Wrote " + out.getCanonicalPath());

    File other = new File(dir, "synthetic_not_danceorg.mdb");
    Files.deleteIfExists(other.toPath());
    try (Database db = DatabaseBuilder.create(Database.FileFormat.V2000, other)) {
      Table recipes = new TableBuilder("Recipes").addColumn(text("Name", 40)).toTable(db);
      recipes.addRow("Example Soup");
    }
    System.out.println("Wrote " + other.getCanonicalPath());
  }

  private static ColumnBuilder text(String name, int length) {
    return new ColumnBuilder(name, DataType.TEXT).setLengthInUnits((short) length);
  }
}
