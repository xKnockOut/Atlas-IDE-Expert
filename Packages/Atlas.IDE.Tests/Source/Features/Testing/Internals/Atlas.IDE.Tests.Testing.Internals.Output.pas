/// <summary>Ausgabe des Testläufers in der Meldungsansicht, auch still für Läufe im Hintergrund.</summary>
/// <remarks>
/// Ausgabe des Testläufers (#69) in der Meldungsansicht (Gruppe Atlas), aus
/// Atlas.IDE.Tests.Testing.Internals.Runner gelöst:
/// - Say schreibt eine Zeile, Failures je Fehlschlag eine anklickbare Zeile,
///   die zur Testmethode springt.
/// - Lauf im Hintergrund (#1775, tests.onSave): Zwischen BeginQuiet und
///   EndQuiet schreibt Tell nichts in die Meldungsansicht, damit kein Fenster
///   aufspringt; Zeilen und Fehlschläge bleiben stehen, bis ShowLast sie auf
///   Klick im Statusfeld zeigt. EndQuiet meldet das Ende über OnQuietEnded,
///   bzw. einmal an den Empfänger aus SendNextEndTo (Serie von Läufen, #1782).
/// - Jump schreibt eine anklickbare Zeile zu einer Stelle (ungetestete
///   Methoden des Projekts, #1783), ShowView zeigt die Meldungsansicht.
/// - Ended meldet das Ende jedes Laufs, ob im Hintergrund oder nicht, mit Testprojekt, Art des Endes und Bericht an
///   OnEnded (Fenster „Atlas-Tests“ bei Fehlschlägen öffnen, #2467).</remarks>
unit Atlas.IDE.Tests.Testing.Internals.Output;

interface

uses
  System.SysUtils,
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Internals.Run;

type
  /// <summary>Ende eines Laufs im Hintergrund (#1775).</summary>
  TAtlasTestsQuietEnd = record
    /// <summary>Ein gültiger Bericht wurde gelesen; sonst steht der Grund in Text.</summary>
    Reported: Boolean;
    Passed: Integer;
    /// <summary>Fehlgeschlagen einschließlich Fehler.</summary>
    Failed: Integer;
    Total: Integer;
    /// <summary>Letzte Zeile des Laufs (Zusammenfassung bzw. Grund).</summary>
    Text: string;
    /// <summary>Ergebnisse des Laufs, wenn Reported (Serie, #1782).</summary>
    Run: TTestRunResult;
  end;
  TAtlasTestsQuietEndProc = reference to procedure(const AEnd: TAtlasTestsQuietEnd);
  /// <summary>Ein Lauf des Testprojekts AProject endete mit AFinish; ARun ist der Bericht (nur mit Report gültig).
  /// </summary>
  TAtlasTestsEndedProc = reference to procedure(const AProject: string; AFinish: TAtlasTestFinish;
    const ARun: TTestRunResult);

  TAtlasIdeTestsOutput = class
  private
    FQuiet: Boolean;
    FLines: TArray<string>;
    FFailures: TArray<TAtlasTestFailure>;
    FOnQuietEnded: TAtlasTestsQuietEndProc;
    FNextEnd: TAtlasTestsQuietEndProc;
    FOnEnded: TAtlasTestsEndedProc;
  public
    /// <summary>Zeile in der Meldungsansicht, immer.</summary>
    class procedure Say(const AText: string); static;
    /// <summary>Zeile eines Laufs: im Hintergrund gemerkt, sonst wie Say.</summary>
    procedure Tell(const AText: string);
    /// <summary>Fehlschläge eines Laufs: im Hintergrund gemerkt, sonst je eine anklickbare Zeile.</summary>
    procedure Failures(const AFailures: TArray<TAtlasTestFailure>);
    /// <summary>Anklickbare Zeile AText, die zu AFileName an ALine und AColumn (0-basiert) springt.</summary>
    class procedure Jump(const AFileName, AText: string; ALine, AColumn: Integer); static;
    /// <summary>Meldungsansicht mit der Gruppe Atlas zeigen.</summary>
    class procedure ShowView; static;
    /// <summary>Ein Lauf im Hintergrund beginnt; vergisst die Zeilen des vorigen.</summary>
    procedure BeginQuiet;
    /// <summary>Ende eines Laufs; nur im Hintergrund wirksam (OnQuietEnded). ARun zählt nur mit AReported.</summary>
    procedure EndQuiet(AReported: Boolean; const ARun: TTestRunResult);
    /// <summary>Ein Lauf startet nicht bzw. endet ohne Bericht: Grund AText melden, Lauf im Hintergrund beenden.
    /// </summary>
    procedure Refuse(const AText: string);
    /// <summary>Das Ende des nächsten Laufs im Hintergrund geht an AProc statt an OnQuietEnded (Serie, #1782); nil
    /// nimmt es zurück.</summary>
    procedure SendNextEndTo(const AProc: TAtlasTestsQuietEndProc);
    /// <summary>Zeilen und Fehlschläge des letzten Laufs im Hintergrund in die Meldungsansicht und diese zeigen;
    /// False ohne solchen Lauf.</summary>
    function ShowLast: Boolean;
    /// <summary>Ein Lauf von AProject endete mit AFinish und Bericht ARun (#2467): an OnEnded.</summary>
    procedure Ended(const AProject: string; AFinish: TAtlasTestFinish; const ARun: TTestRunResult);
    /// <summary>Läuft gerade ein Lauf im Hintergrund?</summary>
    property Quiet: Boolean read FQuiet;
    /// <summary>Ende eines stillen Laufs.</summary>
    property OnQuietEnded: TAtlasTestsQuietEndProc read FOnQuietEnded write FOnQuietEnded;
    /// <summary>Ende eines Laufs mit Ausgabe.</summary>
    property OnEnded: TAtlasTestsEndedProc read FOnEnded write FOnEnded;
  end;

implementation

uses
  Atlas.IDE.Tests.Testing.Internals.Texts,
  Atlas.IDE.Tests.Testing.Contract.Ide,
  Atlas.IDE.Tests.Testing.Internals.Host;

const
  cMessageGroup = 'Atlas';

function ProblemText(const ACase: TTestCaseResult): string;
begin
  Result := TAtlasTestRun.ProblemText(ACase, TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsProblem),
    TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsProblemValues));
end;

{ TAtlasIdeTestsOutput }

class procedure TAtlasIdeTestsOutput.Say(const AText: string);
begin
  TAtlasTestsHost.Ide.MessageTitle(cMessageGroup, AText);
end;

procedure TAtlasIdeTestsOutput.Tell(const AText: string);
begin
  if FQuiet then
  begin
    FLines := FLines + [AText];
  end
  else
  begin
    Say(AText);
  end;
end;

procedure TAtlasIdeTestsOutput.Failures(const AFailures: TArray<TAtlasTestFailure>);
var
  mIde: IAtlasTestsIde;
  mFailure: TAtlasTestFailure;
begin
  if FQuiet then
  begin
    FFailures := AFailures;
    Exit;
  end;
  mIde := TAtlasTestsHost.Ide;
  if (Length(AFailures) = 0) or not mIde.HasMessageView then
  begin
    Exit;
  end;
  for mFailure in AFailures do
  begin
    if mFailure.FileName <> '' then
    begin
      mIde.MessageJump(cMessageGroup, mFailure.FileName, ProblemText(mFailure.Test), 'DUnitX', mFailure.Line + 1,
        mFailure.StartCharacter + 1);
    end
    else
    begin
      mIde.MessageTitle(cMessageGroup, '  ' + ProblemText(mFailure.Test));
    end;
  end;
end;

class procedure TAtlasIdeTestsOutput.Jump(const AFileName, AText: string; ALine, AColumn: Integer);
begin
  TAtlasTestsHost.Ide.MessageJump(cMessageGroup, AFileName, AText, cMessageGroup, ALine + 1, AColumn + 1);
end;

class procedure TAtlasIdeTestsOutput.ShowView;
begin
  TAtlasTestsHost.Ide.ShowMessageView(cMessageGroup);
end;

procedure TAtlasIdeTestsOutput.BeginQuiet;
begin
  FQuiet := True;
  FLines := nil;
  FFailures := nil;
end;

procedure TAtlasIdeTestsOutput.Refuse(const AText: string);
begin
  Tell(AText);
  EndQuiet(False, Default(TTestRunResult));
end;

procedure TAtlasIdeTestsOutput.EndQuiet(AReported: Boolean; const ARun: TTestRunResult);
var
  mEnd: TAtlasTestsQuietEnd;
  mNext: TAtlasTestsQuietEndProc;
begin
  if not FQuiet then
  begin
    Exit;
  end;
  FQuiet := False;
  mEnd := Default(TAtlasTestsQuietEnd);
  mEnd.Reported := AReported;
  if AReported then
  begin
    mEnd.Passed := ARun.Count(TTestOutcome.Passed);
    mEnd.Failed := ARun.Count(TTestOutcome.Failed) + ARun.Count(TTestOutcome.Error);
    mEnd.Total := ARun.Total;
    mEnd.Run := ARun;
  end;
  if Length(FLines) > 0 then
  begin
    mEnd.Text := FLines[High(FLines)];
  end;
  if Assigned(FNextEnd) then
  begin
    // Einmalig: Der Empfänger kann im Aufruf schon den nächsten Lauf anmelden.
    mNext := FNextEnd;
    FNextEnd := nil;
    mNext(mEnd);
  end
  else if Assigned(FOnQuietEnded) then
  begin
    FOnQuietEnded(mEnd);
  end;
end;

procedure TAtlasIdeTestsOutput.SendNextEndTo(const AProc: TAtlasTestsQuietEndProc);
begin
  FNextEnd := AProc;
end;

function TAtlasIdeTestsOutput.ShowLast: Boolean;
var
  mLine: string;
begin
  Result := (Length(FLines) > 0) and not FQuiet and TAtlasTestsHost.Ide.HasMessageView;
  if not Result then
  begin
    Exit;
  end;
  for mLine in FLines do
  begin
    Say(mLine);
  end;
  // FQuiet ist aus: Failures schreibt die Zeilen, statt sie zu merken.
  Failures(FFailures);
  ShowView;
end;

procedure TAtlasIdeTestsOutput.Ended(const AProject: string; AFinish: TAtlasTestFinish; const ARun: TTestRunResult);
begin
  if Assigned(FOnEnded) then
  begin
    FOnEnded(AProject, AFinish, ARun);
  end;
end;

end.
