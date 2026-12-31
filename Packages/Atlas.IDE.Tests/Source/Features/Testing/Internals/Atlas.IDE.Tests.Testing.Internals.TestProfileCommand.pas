/// <summary>Befehl „Was läuft durch diesen Test?“: berührte Units und Methoden in der Meldungsansicht.</summary>
/// <remarks>
/// Befehl „Was läuft durch diesen Test?“ (#2627, statische Fassung): fragt den laufenden Server im Hintergrund
/// (atlas/testProfile für die Testmethode an der Schreibmarke im oberen Editor, Tiefe wie „getestet von“) und
/// schreibt die berührten Units je mit einer Zeile und ihre Methoden als anklickbare Zeilen in die Meldungsansicht;
/// ab tests.profile.wideUnits Units meldet sie „breit“. Die Analyse ist statisch und sagt es.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.TestProfileCommand;

interface

uses
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Tests.Testing.Internals.TestProfile,
  Atlas.IDE.Tests.Testing.Internals.OutputCommand;

type
  /// <summary>Unterbau (Ausgabe, Scope, Stand der späten Antwort) in TAtlasIdeOutputCommand.</summary>
  TAtlasIdeTestProfile = class(TAtlasIdeOutputCommand)
  private
    /// <summary>Antwort AJson lesen und ausgeben; ohne Antwort eine Meldung.</summary>
    procedure Answered(const AJson: string; ADepth, AThreshold: Integer);
    /// <summary>Units und Methoden der Antwort AAnswer ausgeben; ab AThreshold Units „breit“.</summary>
    procedure Report(const AAnswer: TAtlasTestProfileAnswer; ADepth, AThreshold: Integer);
  public
    /// <summary>Befehl sichtbar: „Tests ausführen“ (tests.run) an.</summary>
    class function Wanted(const ASettings: TAtlasPluginSettings): Boolean; static;
    /// <summary>Befehl „Was läuft durch diesen Test?“.</summary>
    procedure Run;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Session.Json,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tests.Testing.Internals.TestProfileTexts,
  Atlas.IDE.Tests.Testing.Contract.Host,
  Atlas.IDE.Tests.Testing.Internals.Host;

const
  // Der Server begrenzt sich auf 10 s; etwas Luft für Index und Antwort.
  cTimeoutMs = 30000;

function UriToPath(AUri: string): string;
begin
  Result := TLspSessionJson.UriToPath(AUri);
end;

/// <summary>Quelltext im oberen Editor mit der Zeile der Schreibmarke (0-basiert); '' ohne.</summary>
function TopSource(out ALine: Integer): string;
begin
  if not TAtlasTestsHost.Ide.TopEditor(Result, ALine) or not SameText(ExtractFileExt(Result), '.pas') then
  begin
    Result := '';
  end;
end;

{ TAtlasIdeTestProfile }

class function TAtlasIdeTestProfile.Wanted(const ASettings: TAtlasPluginSettings): Boolean;
begin
  Result := ASettings.Enabled and ASettings.TestRun;
end;

procedure TAtlasIdeTestProfile.Answered(const AJson: string; ADepth, AThreshold: Integer);
var
  mAnswer: TAtlasTestProfileAnswer;
begin
  FState.Busy := False;
  if (AJson = '') or not TAtlasTestProfile.FromJson(AJson, UriToPath, mAnswer) then
  begin
    FOutput.Say(TAtlasTestProfileStrings.Text(TAtlasTestProfileTextId.Failed));
  end
  else
  begin
    Report(mAnswer, ADepth, AThreshold);
  end;
  FOutput.ShowView;
end;

procedure TAtlasIdeTestProfile.Report(const AAnswer: TAtlasTestProfileAnswer; ADepth, AThreshold: Integer);
var
  mUnit: TAtlasTestProfileUnit;
  mIndex: Integer;
begin
  if not AAnswer.Found then
  begin
    FOutput.Say(TAtlasTestProfileStrings.Text(TAtlasTestProfileTextId.NotFound));
    Exit;
  end;
  FOutput.Say(TAtlasTestProfileStrings.Fmt(TAtlasTestProfileTextId.Title, [AAnswer.TestName, AAnswer.Depth]));
  for mUnit in AAnswer.Units do
  begin
    FOutput.Say(TAtlasTestProfileStrings.UnitLine(mUnit));
    for mIndex := 0 to TAtlasTestProfile.Shown(mUnit) - 1 do
    begin
      FOutput.Jump(mUnit.FileName, TAtlasTestProfileStrings.MethodLine(mUnit.Methods[mIndex]),
        mUnit.Methods[mIndex].Line, mUnit.Methods[mIndex].Character);
    end;
    if TAtlasTestProfile.Shown(mUnit) < Length(mUnit.Methods) then
    begin
      FOutput.Say(TAtlasTestProfileStrings.Fmt(TAtlasTestProfileTextId.More,
        [Length(mUnit.Methods) - TAtlasTestProfile.Shown(mUnit)]));
    end;
  end;
  if Length(AAnswer.Units) = 0 then
  begin
    FOutput.Say(TAtlasTestProfileStrings.Fmt(TAtlasTestProfileTextId.Empty, [ADepth]));
  end
  else
  begin
    FOutput.Say(TAtlasTestProfileStrings.Fmt(TAtlasTestProfileTextId.Summary,
      [Length(AAnswer.Units), AAnswer.MethodCount]));
  end;
  if TAtlasTestProfile.IsWide(AAnswer, AThreshold) then
  begin
    FOutput.Say(TAtlasTestProfileStrings.Fmt(TAtlasTestProfileTextId.Wide, [Length(AAnswer.Units), AThreshold]));
  end;
  FOutput.Say(TAtlasTestProfileStrings.Text(TAtlasTestProfileTextId.StaticHint));
  if AAnswer.Incomplete then
  begin
    FOutput.Say(TAtlasTestProfileStrings.Text(TAtlasTestProfileTextId.Limits));
  end;
end;

procedure TAtlasIdeTestProfile.Run;
var
  mSettings: TAtlasTestingValues;
  mFileName: string;
  mLine, mDepth, mThreshold: Integer;
  mSelf: TAtlasIdeTestProfile;
  mState: IInterface;
begin
  if FState.Busy then
  begin
    Exit;
  end;
  mFileName := TopSource(mLine);
  if mFileName = '' then
  begin
    FOutput.Say(TAtlasTestProfileStrings.Text(TAtlasTestProfileTextId.NoFile));
    FOutput.ShowView;
    Exit;
  end;
  mSettings := TAtlasTestingSettings.Current;
  mDepth := mSettings.TestsCoveredByDepth;
  mThreshold := mSettings.TestsProfileWideUnits;
  mSelf := Self;
  mState := FStateRef;
  FState.Busy := Assigned(FScopeOf) and TAtlasTestsHost.RunRequestAsync(FScopeOf(), TAtlasFeature.Build,
    TAtlasTestsServerRequest.Create(TAtlasTestProfile.cMethod,
    TAtlasTestProfile.Params(TLspSessionJson.PathToUri(mFileName), TAtlasTestsHost.CurrentText(mFileName), mLine, 0,
    mDepth), cTimeoutMs, CancelledFor(mState)),
    procedure(AJson: string)
    begin
      // Der Befehl kann vor der Antwort gehen (Tests ausführen aus): dann nichts mehr anfassen (Regel 3).
      if IsAlive(mState) then
      begin
        mSelf.Answered(AJson, mDepth, mThreshold);
      end;
    end);
  if FState.Busy then
  begin
    FOutput.Say(TAtlasTestProfileStrings.Text(TAtlasTestProfileTextId.Running));
  end
  else
  begin
    FOutput.Say(TAtlasTestProfileStrings.Text(TAtlasTestProfileTextId.NoServer));
  end;
  FOutput.ShowView;
end;

end.
