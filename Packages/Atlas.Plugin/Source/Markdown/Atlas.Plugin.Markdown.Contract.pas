/// <summary>Vertrag des Markdown-Bausteins: Blöcke, Stücke, Punkte und Fortschritt einer Checkliste.</summary>
/// <remarks>
/// Typen des Markdown-Bausteins, die Fenster und Ablauf teilen: Blöcke und Stücke einer Beschreibung (#1264, #1273),
/// dazu Punkt und Fortschritt einer Checkliste (#1274). Nutzer sind die Issue-Vorschau des Trackers und die
/// Notiz-Kacheln der Willkommensseite (#3807).</remarks>
unit Atlas.Plugin.Markdown.Contract;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Documentation.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Art eines Blocks.</summary>
  TAtlasMarkdownBlockKind = (Paragraph, Heading, Bullet, Quote, Code, Table, Rule, Image);
  /// <summary>Aufgabenkästchen eines Listenpunkts (#1273).</summary>
  TAtlasMarkdownTask = (None, Open, Done);
  /// <summary>Darstellung der Aufgabenlisten (#1273): Kästchen ☐/☑, Text wie geschrieben ("[ ] …") bzw. Kästchen
  /// mit Ziel TAtlasMarkdown.TaskTarget an der Marke.</summary>
  TAtlasMarkdownTasks = (Boxes, Plain, Clickable);
{$SCOPEDENUMS OFF}

  /// <summary>Link oder Bild im Markdown.</summary>
  TAtlasMarkdownLink = record
    /// <summary>Text des Links bzw. Alternativtext des Bilds.</summary>
    Text: string;
    /// <summary>Wie im Text: absolut oder relativ (YouTrack: Name eines Anhangs).</summary>
    Url: string;
    /// <summary>Verweis mit Text AText auf AUrl.</summary>
    class function Create(const AText, AUrl: string): TAtlasMarkdownLink; static;
  end;

  /// <summary>Block eines Textes: Absatz, Überschrift, Listenpunkt, Zitat, Code, Tabelle, Trennlinie, Bild.</summary>
  TAtlasMarkdownBlock = record
    /// <summary>Art des Blocks; bestimmt, welche Felder gelten.</summary>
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
    /// <summary>Bullet: erste Zeile im Text (ab 0); sonst -1.</summary>
    Line: Integer;
    /// <summary>Bullet: letzte Zeile im Text samt Fortsetzungszeilen; sonst -1.</summary>
    LastLine: Integer;
    /// <summary>Code: Sprache des Zauns ('' ohne); Image: Adresse.</summary>
    Info: string;
    /// <summary>Table: Zeilen mit Zellen (Markdown), die erste ist die Kopfzeile.</summary>
    Rows: TArray<TArray<string>>;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Art eines Stücks: gesetzter Text oder Bild.</summary>
  TAtlasMarkdownSegmentKind = (Doc, Image);
{$SCOPEDENUMS OFF}

  /// <summary>Stück der Vorschau: gesetzter Text oder ein alleinstehendes Bild.</summary>
  TAtlasMarkdownSegment = record
    /// <summary>Art des Stücks.</summary>
    Kind: TAtlasMarkdownSegmentKind;
    /// <summary>Doc: gesetzter Text.</summary>
    Doc: TAtlasDoc;
    /// <summary>Image: das Bild.</summary>
    Image: TAtlasMarkdownLink;
  end;

  /// <summary>Aufgabenpunkt einer Beschreibung.</summary>
  TAtlasChecklistItem = record
    /// <summary>Nummer unter den Punkten der Beschreibung, ab 0 (wie das Kästchen in der Vorschau).</summary>
    Index: Integer;
    /// <summary>Zeile im Text, ab 0; Zeilenenden CRLF, LF und CR zählen je als ein Umbruch.</summary>
    Line: Integer;
    /// <summary>Letzte Zeile des Punkts samt Fortsetzungszeilen.</summary>
    LastLine: Integer;
    /// <summary>Die Zeile wie im Text, ohne Zeilenende.</summary>
    LineText: string;
    /// <summary>Markdown hinter dem Kästchen (mit Fortsetzungszeilen, Umbrüche als #10).</summary>
    Text: string;
    /// <summary>Punkt ist abgehakt.</summary>
    Checked: Boolean;
    /// <summary>Listenebene ab 1.</summary>
    Level: Integer;
  end;

  /// <summary>Fortschritt einer Checkliste.</summary>
  TAtlasChecklistProgress = record
    /// <summary>Erledigte Punkte.</summary>
    Done: Integer;
    /// <summary>Alle Punkte.</summary>
    Total: Integer;
    /// <summary>Mindestens ein Punkt.</summary>
    function Any: Boolean;
    /// <summary>"3/5"; '' ohne Punkte.</summary>
    function Text: string;
    /// <summary>Fortschritt mit ADone erledigten von ATotal Punkten.</summary>
    class function Create(ADone, ATotal: Integer): TAtlasChecklistProgress; static;
  end;

implementation

{ TAtlasMarkdownLink }

class function TAtlasMarkdownLink.Create(const AText, AUrl: string): TAtlasMarkdownLink;
begin
  Result.Text := AText;
  Result.Url := AUrl;
end;

{ TAtlasChecklistProgress }

function TAtlasChecklistProgress.Any: Boolean;
begin
  Result := Total > 0;
end;

function TAtlasChecklistProgress.Text: string;
begin
  Result := '';
  if Any then
  begin
    Result := IntToStr(Done) + '/' + IntToStr(Total);
  end;
end;

class function TAtlasChecklistProgress.Create(ADone, ATotal: Integer): TAtlasChecklistProgress;
begin
  Result.Done := ADone;
  Result.Total := ATotal;
end;

end.
