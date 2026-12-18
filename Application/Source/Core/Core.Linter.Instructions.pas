/// <summary>--write-instructions und --check-instructions: Anweisungsdateien für KI-Assistenten ohne Editor.</summary>
/// <remarks>
/// Host-Rolle Core: --write-instructions und --check-instructions (#2615), Anweisungsdateien für KI-Assistenten
/// ohne Editor. Ordner aus --check (Standard: aktueller Ordner), atlas.json darin oder darüber wie bei --check. Je
/// Datei eine Zeile auf stderr. Exit-Code: --check-instructions 1, wenn ein Abschnitt fehlt oder veraltet ist;
/// --write-instructions 3, wenn eine Datei nicht geschrieben werden konnte; sonst 0.</remarks>
unit Core.Linter.Instructions;

interface

uses
  Core.CommandLine,
  Core.Linter.Host;

type
  TLinterInstructions = class
  public
    /// <summary>Schreibt bzw. prüft die Anweisungsdateien im Ordner aus AOptions; Exit-Code.</summary>
    class function Run(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Output,
  Atlas.Common.Localization.Texts,
  Core.Linter.Output,
  Core.Linter.Settings;

{$SCOPEDENUMS ON}

type
  TLinterInstructionsText = (Current, Stale, Missing, Written, Failed, NoFiles);

const
  cTexts: array[TLinterInstructionsText] of TAtlasText = (
    (De: '%s: Anweisungen aktuell'; En: '%s: instructions up to date'),
    (De: '%s: Anweisungen veraltet'; En: '%s: instructions out of date'),
    (De: '%s: Abschnitt fehlt'; En: '%s: section missing'),
    (De: '%s: Anweisungen geschrieben'; En: '%s: instructions written'),
    (De: '%s: nicht geschrieben (%s)'; En: '%s: not written (%s)'),
    (De: 'Keine Anweisungsdatei in assistants.instructions.file';
     En: 'No instruction file in assistants.instructions.file'));

{$SCOPEDENUMS OFF}

const
  cStateTexts: array[TCoreInstructionsState] of TLinterInstructionsText = (TLinterInstructionsText.Current,
    TLinterInstructionsText.Stale, TLinterInstructionsText.Missing);

/// <summary>Zeile zu einer Datei auf stderr; False, wenn Schreiben scheiterte.</summary>
function Report(const AFile: TCoreInstructionsFile): Boolean;
begin
  Result := AFile.Error = '';
  if not Result then
  begin
    TLinterOutput.Error(cTexts[TLinterInstructionsText.Failed].Fmt([AFile.FileName, AFile.Error]));
  end
  else if AFile.Written then
  begin
    TLinterOutput.Error(cTexts[TLinterInstructionsText.Written].Fmt([AFile.FileName]));
  end
  else
  begin
    TLinterOutput.Error(cTexts[cStateTexts[AFile.State]].Fmt([AFile.FileName]));
  end;
end;

/// <summary>Dateien, deren Abschnitt fehlt oder veraltet ist und die nicht geschrieben wurden.</summary>
function StaleCount(const AFiles: TArray<TCoreInstructionsFile>): Integer;
var
  mFile: TCoreInstructionsFile;
begin
  Result := 0;
  for mFile in AFiles do
  begin
    if (mFile.State <> TCoreInstructionsState.Current) and not mFile.Written then
    begin
      Inc(Result);
    end;
  end;
end;

{ TLinterInstructions }

class function TLinterInstructions.Run(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost):
  Integer;
var
  mTarget: TLinterTarget;
  mSettings: TServerSettings;
  mFiles: TArray<TCoreInstructionsFile>;
  mFile: TCoreInstructionsFile;
  mRoot: string;
begin
  if not TLinterTarget.ResolveOrCurrent(AOptions.CheckTarget, mTarget) then
  begin
    Exit(TFindingsOutput.cExitFailure);
  end;
  mSettings := TLinterSettings.Load(mTarget.ConfigRoot);
  if mSettings.AssistantsInstructionFiles = nil then
  begin
    TLinterOutput.Error(cTexts[TLinterInstructionsText.NoFiles].Text);
    Exit(TFindingsOutput.cExitFailure);
  end;
  // Pfade relativ zum Ordner der atlas.json wie im Server, ohne Datei zum Ordner des Ziels.
  mRoot := ExtractFileDir(TLinterSettings.ConfigFileOf(mTarget.ConfigRoot));
  // --check-instructions geht vor: Wer beides angibt, will nur wissen, ob es stimmt.
  mFiles := AHost.Instructions(mRoot, mSettings,
    AOptions.WriteInstructions and not AOptions.CheckInstructions);
  Result := TFindingsOutput.cExitClean;
  for mFile in mFiles do
  begin
    if not Report(mFile) then
    begin
      Result := TFindingsOutput.cExitFailure;
    end;
  end;
  if (Result = TFindingsOutput.cExitClean) and (StaleCount(mFiles) > 0) then
  begin
    Result := TFindingsOutput.cExitFindings;
  end;
end;

initialization
  TAtlasTextTables.Add('Core.Linter.Instructions', cTexts);

end.
