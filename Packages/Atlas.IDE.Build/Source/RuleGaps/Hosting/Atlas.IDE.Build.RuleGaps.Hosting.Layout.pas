/// <summary>Layout-Rechnung des Dialogs „Atlas-Regellücken“ ohne VCL: Höhen der drei Flächen, Mindestmaße und die
/// gemerkte Größe.</summary>
/// <remarks>
/// Layout-Rechnung des Dialogs „Atlas-Regellücken“ (#3933) ohne VCL, damit sie testbar ist. Von oben stehen
/// Gruppenliste, Teiler, Überschrift, Stellenliste und Ausschnitt. Die Gruppenliste nimmt die freie Höhe; steht sie auf
/// ihrer Mindesthöhe, gibt zuerst der Ausschnitt nach, dann die Stellenliste. Reichen alle Mindesthöhen nicht, ist der
/// Inhalt höher als die Fläche und rollt. Alle Maße in logischen Pixeln bei 96 dpi; der Dialog rechnet die Fläche
/// vorher um und die Höhen danach.</remarks>
unit Atlas.IDE.Build.RuleGaps.Hosting.Layout;

interface

uses
  System.Types;

type
  /// <summary>Höhen der Flächen; Content ist die Höhe des Inhalts (größer als die Fläche: er rollt).</summary>
  TAtlasRuleGapHeights = record
    Groups: Integer;
    Sites: Integer;
    Snippet: Integer;
    Content: Integer;
  end;

  TAtlasRuleGapLayout = class
  public const
    /// <summary>Kleinste und erste Innengröße des Dialogs.</summary>
    cMinWidth = 480;
    cMinHeight = 400;
    cDefaultWidth = 760;
    cDefaultHeight = 470;
    /// <summary>Größer merkt sich der Dialog nichts (Schutz vor unsinnigen Werten in den Einstellungen).</summary>
    cMaxSize = 10000;
    /// <summary>Mindesthöhen der drei Flächen.</summary>
    cMinGroups = 80;
    cMinSites = 60;
    cMinSnippet = 36;
    /// <summary>Vorgaben für Stellenliste und Ausschnitt.</summary>
    cSites = 100;
    cSnippet = 44;
    /// <summary>Teiler, Überschrift „Stellen“ und Abstand über dem Ausschnitt.</summary>
    cSplitter = 4;
    cHeading = 20;
    cGap = 4;
    /// <summary>Hinweiszeile oben: Platz für zwei Zeilen.</summary>
    cNote = 34;
    /// <summary>Spalten; Beispiel und Stelle füllen den Rest und werden nie schmaler.</summary>
    cCodeColumn = 70;
    cCountColumn = 60;
    cLastColumn = 120;
    cDelphiColumn = 60;
    cMinExampleColumn = 200;
    cMinPlaceColumn = 160;
    cMessageColumn = 260;
  public
    /// <summary>Höhen bei AAvailable Pixeln Fläche; ASites: gewünschte Höhe der Stellenliste (zuletzt gezogen).
    /// </summary>
    class function Heights(AAvailable, ASites: Integer): TAtlasRuleGapHeights; static;
    /// <summary>Gemerkte Größe „760x470“; bei leerem, unlesbarem oder zu großem Text die Vorgabe, nie kleiner als die
    /// Mindestgröße.</summary>
    class function SizeOf(const AText: string): TSize; static;
    /// <summary>ASize als Text für die Einstellungen.</summary>
    class function SizeText(const ASize: TSize): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math;

const
  cSeparator = 'x';

{ TAtlasRuleGapLayout }

class function TAtlasRuleGapLayout.Heights(AAvailable, ASites: Integer): TAtlasRuleGapHeights;
const
  cFixed = cSplitter + cHeading + cGap;
var
  mRest: Integer;
begin
  // Ohne die Mindesthöhen bleibt mRest zum Verteilen: Stellenliste vor Ausschnitt, alles Weitere der Gruppenliste.
  mRest := Max(0, AAvailable - cFixed - cMinGroups - cMinSites - cMinSnippet);
  Result.Sites := cMinSites + EnsureRange(ASites - cMinSites, 0, mRest);
  mRest := mRest - (Result.Sites - cMinSites);
  Result.Snippet := cMinSnippet + Min(cSnippet - cMinSnippet, mRest);
  mRest := mRest - (Result.Snippet - cMinSnippet);
  Result.Groups := cMinGroups + mRest;
  Result.Content := cFixed + Result.Groups + Result.Sites + Result.Snippet;
end;

class function TAtlasRuleGapLayout.SizeOf(const AText: string): TSize;
var
  mParts: TArray<string>;
  mWidth, mHeight: Integer;
begin
  mWidth := 0;
  mHeight := 0;
  mParts := AText.Split([cSeparator]);
  if (Length(mParts) <> 2) or not TryStrToInt(mParts[0], mWidth) or not TryStrToInt(mParts[1], mHeight) or
    not InRange(mWidth, 1, cMaxSize) or not InRange(mHeight, 1, cMaxSize) then
  begin
    mWidth := cDefaultWidth;
    mHeight := cDefaultHeight;
  end;
  Result := TSize.Create(Max(cMinWidth, mWidth), Max(cMinHeight, mHeight));
end;

class function TAtlasRuleGapLayout.SizeText(const ASize: TSize): string;
begin
  Result := IntToStr(ASize.cx) + cSeparator + IntToStr(ASize.cy);
end;

end.
