/// <summary>Abfrage-Hilfe in der Issue-Suche der Befehlspalette (#2438, issues.queryAssist).</summary>
/// <remarks>
/// Fragt zum Suchtext der Palette nach Vorschlägen und Fehlerstellen und
/// ergänzt damit die Gruppe „Issues“. Wann gefragt wird und was daraus steht,
/// entscheidet Atlas.IDE.Tracker.Issues.Internals.PaletteAssistPlan.
/// - Suche und Hilfe laufen unabhängig; jede Ankunft zeigt die Gruppe neu.
/// - Die Palette hat keine bewegliche Einfügemarke: Sie steht am Ende.
/// - Jede Eingabe verwirft die Antwort und bricht die laufende Frage ab.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IdePaletteAssist;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Commands.Palette,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist;

type
  /// <summary>Antwort zum aktuellen Suchtext der Palette.</summary>
  TAtlasIdePaletteAssist = class
  private
    /// <summary>Fragt den Tracker.</summary>
    FAssist: IAtlasQueryAssist;
    /// <summary>Läuft nach jeder Antwort.</summary>
    FOnAnswer: TProc;
    /// <summary>Auslöser der Suche („#“).</summary>
    FPrefix: string;
    /// <summary>Text der Abfrage dahinter; '' = nichts zu fragen.</summary>
    FText: string;
    /// <summary>Letzte Antwort zu FText.</summary>
    FAnswer: TAtlasQueryAnswer;
    /// <summary>Übernimmt AAnswer, wenn sie zum aktuellen Text gehört.</summary>
    procedure Answered(const AAnswer: TAtlasQueryAnswer);
  public
    /// <summary>Hilfe über AAssist; AOnAnswer läuft im Hauptthread, wenn eine Antwort da ist.</summary>
    constructor Create(const AAssist: IAtlasQueryAssist; const AOnAnswer: TProc);
    /// <summary>Neue Eingabe APattern mit der erkannten Suche AQuery: verwirft die Antwort und die laufende Frage.
    /// </summary>
    procedure Changed(const APattern: string; const AQuery: TAtlasIssueSearchQuery);
    /// <summary>Fragt zur aktuellen Eingabe beim Tracker ATarget, wenn sie eine Abfrage ist.</summary>
    procedure Ask(const ATarget: TAtlasTrackerTarget);
    /// <summary>Palette zu bzw. Eingabe ohne Suche: nichts mehr fragen, nichts mehr zeigen.</summary>
    procedure Clear;
    /// <summary>AGroup mit den Vorschlägen und der Fehlerstelle der letzten Antwort.</summary>
    function Extend(const AGroup: TAtlasPaletteGroup): TAtlasPaletteGroup;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.PaletteAssistPlan,
  Atlas.IDE.Tracker.Issues.Internals.Settings;

{ TAtlasIdePaletteAssist }

constructor TAtlasIdePaletteAssist.Create(const AAssist: IAtlasQueryAssist; const AOnAnswer: TProc);
begin
  inherited Create;
  FAssist := AAssist;
  FOnAnswer := AOnAnswer;
end;

procedure TAtlasIdePaletteAssist.Changed(const APattern: string; const AQuery: TAtlasIssueSearchQuery);
begin
  Clear;
  if TAtlasTrackerIssuesSettings.Current.IssuesQueryAssist then
  begin
    TAtlasPaletteAssistPlan.Split(APattern, AQuery, FPrefix, FText);
  end;
end;

procedure TAtlasIdePaletteAssist.Ask(const ATarget: TAtlasTrackerTarget);
begin
  if FText <> '' then
  begin
    FAssist.Ask(ATarget, FText, Length(FText), Answered);
  end;
end;

procedure TAtlasIdePaletteAssist.Answered(const AAnswer: TAtlasQueryAnswer);
begin
  if (FText <> '') and (AAnswer.Text = FText) then
  begin
    FAnswer := AAnswer;
    FOnAnswer();
  end;
end;

procedure TAtlasIdePaletteAssist.Clear;
begin
  FPrefix := '';
  FText := '';
  FAnswer := TAtlasQueryAnswer.None('', 0);
  FAssist.Cancel;
end;

function TAtlasIdePaletteAssist.Extend(const AGroup: TAtlasPaletteGroup): TAtlasPaletteGroup;
begin
  Result := TAtlasPaletteAssistPlan.Extended(AGroup, FPrefix, FAnswer);
end;

end.
