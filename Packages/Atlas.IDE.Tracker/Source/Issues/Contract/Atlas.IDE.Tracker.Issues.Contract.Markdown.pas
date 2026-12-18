/// <summary>Blöcke und Stücke des Markdowns einer Issue-Beschreibung, die Fenster und Ablauf teilen.</summary>
/// <remarks>
/// Blöcke und Stücke des Markdowns einer Issue-Beschreibung (#1264, #1273), die Fenster und Ablauf teilen.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Markdown;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Documentation.Contract;

type
{$SCOPEDENUMS ON}
  TAtlasMarkdownBlockKind = (Paragraph, Heading, Bullet, Quote, Code, Table, Rule, Image);
  /// <summary>Aufgabenkästchen eines Listenpunkts (#1273).</summary>
  TAtlasMarkdownTask = (None, Open, Done);
  /// <summary>Darstellung der Aufgabenlisten (#1273): Kästchen ☐/☑, Text wie geschrieben ("[ ] …") bzw. Kästchen
  /// mit Ziel TAtlasTrackerMarkdown.TaskTarget an der Marke.</summary>
  TAtlasMarkdownTasks = (Boxes, Plain, Clickable);
{$SCOPEDENUMS OFF}

  /// <summary>Link oder Bild im Markdown.</summary>
  TAtlasMarkdownLink = record
    Text: string;
    /// <summary>Wie im Text: absolut oder relativ (YouTrack: Name eines Anhangs).</summary>
    Url: string;
    /// <summary>Verweis mit Text AText auf AUrl.</summary>
    class function Create(const AText, AUrl: string): TAtlasMarkdownLink; static;
  end;

  TAtlasMarkdownBlock = record
    Kind: TAtlasMarkdownBlockKind;
    /// <summary>Heading: 1–6; Bullet: Listenebene ab 1; sonst 0.</summary>
    Level: Integer;
    /// <summary>Paragraph, Heading, Bullet, Quote: Markdown der Zeile(n), Umbrüche als #10; Code: Quelltext;
    /// Image: Alternativtext.</summary>
    Text: string;
    /// <summary>Bullet: "•", "1.", "☐" bzw. "☑".</summary>
    Marker: string;
    /// <summary>Bullet: Marke der Liste ohne Kästchen ("•" bzw. "1.").</summary>
    ListMarker: string;
    /// <summary>Bullet: Aufgabenkästchen (#1273).</summary>
    Task: TAtlasMarkdownTask;
    /// <summary>Bullet: erste und letzte Zeile im Text (ab 0, samt Fortsetzungszeilen); sonst -1.</summary>
    Line: Integer;
    LastLine: Integer;
    /// <summary>Code: Sprache des Zauns ('' ohne); Image: Adresse.</summary>
    Info: string;
    /// <summary>Table: Zeilen mit Zellen (Markdown), die erste ist die Kopfzeile.</summary>
    Rows: TArray<TArray<string>>;
  end;

{$SCOPEDENUMS ON}
  TAtlasMarkdownSegmentKind = (Doc, Image);
{$SCOPEDENUMS OFF}

  /// <summary>Stück der Vorschau: gesetzter Text oder ein alleinstehendes Bild.</summary>
  TAtlasMarkdownSegment = record
    Kind: TAtlasMarkdownSegmentKind;
    Doc: TAtlasDoc;
    Image: TAtlasMarkdownLink;
  end;

implementation

class function TAtlasMarkdownLink.Create(const AText, AUrl: string): TAtlasMarkdownLink;
begin
  Result.Text := AText;
  Result.Url := AUrl;
end;

end.
