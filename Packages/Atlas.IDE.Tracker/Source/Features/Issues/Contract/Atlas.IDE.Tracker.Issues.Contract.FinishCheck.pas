/// <summary>Verträge der Prüfung beim Beenden eines Issues: Ergebnis, Befund, Vermutung und Dialog.</summary>
/// <remarks>
/// Verträge der Prüfung beim Beenden eines Issues (#2053): das Ergebnis mit seinen drei festen Abschnitten und der
/// Einschätzung des KI-Anbieters, der Befund in einer geänderten Zeile und der Dialog, der alles zeigt. Bewertet wird
/// in Atlas.IDE.Tracker.Issues.Internals.FinishCheck, gesammelt in Atlas.IDE.Tracker.Issues.Internals.FinishRun,
/// gezeigt in Atlas.IDE.Tracker.Issues.Hosting.FinishDialog.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.FinishCheck;

interface

uses
  System.SysUtils;

type
{$SCOPEDENUMS ON}
  /// <summary>Bewertung eines Abschnitts: in Ordnung, Warnung, läuft noch, nicht (vollständig) geprüft,
  /// abgeschaltet, Vermutung (wertet nichts).</summary>
  TAtlasFinishState = (Ok, Warning, Running, NotChecked, Off, Guess);
  /// <summary>Gesamturteil: Prüfung aus, läuft noch, alles grün („Beenden“) oder Warnungen („Trotzdem beenden“).
  /// </summary>
  TAtlasFinishVerdict = (Disabled, Running, Passed, Warnings);
  /// <summary>Antwort im Dialog: nicht beenden, nach der Prüfung beenden, ohne Prüfung beenden.</summary>
  TAtlasFinishDecision = (Cancel, Finish, Skip);
{$SCOPEDENUMS OFF}

  /// <summary>Ein neuer Atlas-Befund in einer geänderten Zeile.</summary>
  TAtlasFinishFinding = record
    /// <summary>Kennung der Regel, z. B. „metric-method-length“.</summary>
    RuleId: string;
    /// <summary>Meldung der Regel; '' ohne.</summary>
    Message: string;
    /// <summary>Voller Pfad der Datei.</summary>
    FileName: string;
    /// <summary>Zeile ab 1.</summary>
    Line: Integer;
    /// <summary>Befund der Regel ARuleId mit der Meldung AMessage in Zeile ALine der Datei AFileName.</summary>
    class function Create(const ARuleId, AMessage, AFileName: string; ALine: Integer): TAtlasFinishFinding; static;
    /// <summary>„metric-method-length Methode hat 70 Zeilen (IssueStart.pas:212)“.</summary>
    function Text: string;
  end;

  /// <summary>Vermutung des KI-Anbieters zu einem Punkt der Checkliste.</summary>
  TAtlasFinishGuess = record
    /// <summary>Wortlaut des Punkts.</summary>
    Item: string;
    /// <summary>Voller Pfad der Datei, die ihn belegen soll; '' = nicht erkennbar.</summary>
    FileName: string;
    /// <summary>Zeile ab 1; 0 = nicht erkennbar.</summary>
    Line: Integer;
    /// <summary>Kurzer Grund des Modells; '' ohne.</summary>
    Why: string;
    /// <summary>Punkt AItem, nicht erkennbar.</summary>
    class function Create(const AItem: string): TAtlasFinishGuess; static;
    /// <summary>Nennt die Vermutung eine Stelle?</summary>
    function Covered: Boolean;
  end;

  /// <summary>Ein Abschnitt des Dialogs.</summary>
  TAtlasFinishSection = record
    /// <summary>Bewertung; bestimmt das Zeichen vor der Überschrift.</summary>
    State: TAtlasFinishState;
    /// <summary>Überschrift, z. B. „Checkliste 3/5“.</summary>
    Title: string;
    /// <summary>Kurzer Stand, z. B. „2 offen“.</summary>
    Brief: string;
    /// <summary>Einzelne Punkte zum Stand: offene Punkte der Checkliste bzw. Befunde; leer ohne.</summary>
    Lines: TArray<string>;
    /// <summary>Weder Warnung noch „nicht geprüft“ noch laufend.</summary>
    function Green: Boolean;
    /// <summary>Stand und Punkte in einer Zeile, z. B. „2 offen: Handtest · Delphi-Build 0/0/0“.</summary>
    function Detail: string;
  end;

  /// <summary>Ergebnis der Prüfung, auch ein vorläufiges.</summary>
  TAtlasFinishResult = record
    /// <summary>Gesamturteil.</summary>
    Verdict: TAtlasFinishVerdict;
    /// <summary>Titel des Dialogs, z. B. „#1926 beenden“.</summary>
    Caption: string;
    /// <summary>Passed, und jeder Abschnitt ist vollständig geprüft: Die eine Zeile Summary genügt.</summary>
    Complete: Boolean;
    /// <summary>Eine Zeile für alles, wenn alles Geprüfte grün ist, bzw. dass die Prüfung läuft; sonst ''.</summary>
    Summary: string;
    /// <summary>Abschnitt Checkliste.</summary>
    Checklist: TAtlasFinishSection;
    /// <summary>Abschnitt betroffene Tests.</summary>
    Tests: TAtlasFinishSection;
    /// <summary>Abschnitt Atlas-Befunde in geänderten Zeilen.</summary>
    Findings: TAtlasFinishSection;
    /// <summary>Die Befunde zu Findings.Lines, in derselben Reihenfolge.</summary>
    Found: TArray<TAtlasFinishFinding>;
    /// <summary>Abschnitt Einschätzung des KI-Anbieters; Off = nicht zeigen. Er zählt weder für das Urteil noch für
    /// Complete.</summary>
    Guess: TAtlasFinishSection;
    /// <summary>Die Vermutungen zu Guess.Lines, in derselben Reihenfolge.</summary>
    Guesses: TArray<TAtlasFinishGuess>;
    /// <summary>Titel und Abschnitte zeilenweise (CRLF); bei Complete eine Zeile statt der festen Prüfungen; '' bei
    /// Disabled.</summary>
    function Text: string;
  end;

  /// <summary>Ereignisse des Dialogs; nil = nichts.</summary>
  TAtlasFinishDialogEvents = record
    /// <summary>„Jetzt laufen lassen“: betroffene Tests starten; der Dialog bleibt offen. nil: ohne diesen Knopf.
    /// </summary>
    RunTests: TProc;
    /// <summary>Klick auf einen Befund oder eine Vermutung mit Stelle: zu Datei und Zeile (ab 1) springen; der Dialog
    /// bleibt offen.</summary>
    OpenPlace: TProc<string, Integer>;
    /// <summary>Der Dialog ist zu, genau einmal; mit der Antwort (Schließen und Esc = Cancel).</summary>
    Closed: TProc<TAtlasFinishDecision>;
  end;

  /// <summary>Der offene Dialog „#1926 beenden“ (nicht modal); nach dem Schließen wirkungslos.</summary>
  IAtlasFinishDialog = interface
    ['{C01B159F-F188-44A6-A27A-6E93F5A096EA}']
    /// <summary>Neuen Stand der Prüfung zeigen.</summary>
    procedure ShowResult(const AResult: TAtlasFinishResult);
    /// <summary>Ohne Ereignisse schließen und freigeben (Stop): Closed ruft nicht mehr zurück.</summary>
    procedure Discard;
  end;

  /// <summary>Dialog der Prüfung beim Beenden; ohne Fenster die stille Fassung (Open liefert nil).</summary>
  IAtlasFinishDialogs = interface
    ['{D5904979-D33A-45E2-B755-2F244A71C1D2}']
    /// <summary>Dialog mit dem Stand AResult zeigen; er meldet sich über AEvents. nil ohne Fenster.</summary>
    function Open(const AResult: TAtlasFinishResult; const AEvents: TAtlasFinishDialogEvents): IAtlasFinishDialog;
  end;

implementation

const
  /// <summary>Trennt die Punkte in der Fassung in einer Zeile.</summary>
  cSeparator = ' · ';
  /// <summary>Trennt die Zeilen von TAtlasFinishResult.Text.</summary>
  cBreak = #13#10;

{ TAtlasFinishFinding }

class function TAtlasFinishFinding.Create(const ARuleId, AMessage, AFileName: string; ALine: Integer):
  TAtlasFinishFinding;
begin
  Result.RuleId := ARuleId;
  Result.Message := AMessage;
  Result.FileName := AFileName;
  Result.Line := ALine;
end;

function TAtlasFinishFinding.Text: string;
begin
  Result := RuleId;
  if Message <> '' then
  begin
    Result := Result + ' ' + Message;
  end;
  // LastDelimiter statt ExtractFileName: Der Pfad kann beide Trenner enthalten.
  Result := Format('%s (%s:%d)', [Result, Copy(FileName, LastDelimiter('\/', FileName) + 1, MaxInt), Line]);
end;

{ TAtlasFinishGuess }

class function TAtlasFinishGuess.Create(const AItem: string): TAtlasFinishGuess;
begin
  Result := Default(TAtlasFinishGuess);
  Result.Item := AItem;
end;

function TAtlasFinishGuess.Covered: Boolean;
begin
  Result := FileName <> '';
end;

{ TAtlasFinishSection }

function TAtlasFinishSection.Green: Boolean;
begin
  Result := State in [TAtlasFinishState.Ok, TAtlasFinishState.Off];
end;

function TAtlasFinishSection.Detail: string;
begin
  Result := Brief;
  if Lines <> nil then
  begin
    Result := Result + ': ' + string.Join(cSeparator, Lines);
  end;
end;

{ TAtlasFinishResult }

function TAtlasFinishResult.Text: string;
begin
  Result := '';
  if Verdict = TAtlasFinishVerdict.Disabled then
  begin
    Exit;
  end;
  if Complete then
  begin
    Result := Caption + cBreak + Summary;
  end
  else
  begin
    Result := string.Join(cBreak, [Caption, Checklist.Title + ': ' + Checklist.Detail,
      Tests.Title + ': ' + Tests.Detail, Findings.Title + ': ' + Findings.Detail]);
  end;
  if Guess.State <> TAtlasFinishState.Off then
  begin
    Result := Result + cBreak + Guess.Title + ': ' + Guess.Detail;
  end;
end;

end.
