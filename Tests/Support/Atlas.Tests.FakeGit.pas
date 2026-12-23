/// <summary>Git-Zugang (TGitCall) für Tests, dessen Antworten eine Funktion des Tests liefert.</summary>
/// <remarks>
/// Call macht aus einer Funktion, die nur „gelungen“ und einen Text kennt, einen Zugang: gelungen ist Exit-Code 0 mit
/// dem Text als Ausgabe, sonst Exit-Code 128 (wie „fatal: …“) mit dem Text als stderr. Wo ein Test einen bestimmten
/// Exit-Code braucht, baut er das Ergebnis mit Ended.</remarks>
unit Atlas.Tests.FakeGit;

interface

uses
  Core.GitCall;

type
  /// <summary>Antwort auf git mit AArgs im Ordner AFolder: True mit der Ausgabe, False mit der Fehlermeldung in
  /// AOutput.</summary>
  TFakeGitAnswer = reference to function(const AFolder: string; const AArgs: TArray<string>; out AOutput: string):
    Boolean;

  /// <summary>Baut Git-Zugänge und Ergebnisse für Tests.</summary>
  TFakeGit = class
  public const
    /// <summary>Exit-Code, mit dem git nach „fatal: …“ endet.</summary>
    cFatal = 128;
  public
    /// <summary>Ergebnis eines Aufrufs, der mit AExitCode endete: AText ist bei 0 und 1 die Ausgabe, sonst
    /// stderr.</summary>
    class function Ended(AExitCode: Integer; const AText: string): TToolResult; static;
    /// <summary>Zugang, der jeden Aufruf mit AAnswer beantwortet.</summary>
    class function Call(const AAnswer: TFakeGitAnswer): TGitCall; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract;

class function TFakeGit.Ended(AExitCode: Integer; const AText: string): TToolResult;
var
  mRun: TAtlasVcsRunResult;
begin
  mRun := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Ok, AExitCode, nil);
  if AExitCode in [0, 1] then
  begin
    mRun.Output := TEncoding.UTF8.GetBytes(AText);
  end
  else
  begin
    mRun.ErrorText := AText;
  end;
  Result := TToolResult.From(mRun, 'git', 0);
end;

class function TFakeGit.Call(const AAnswer: TFakeGitAnswer): TGitCall;
begin
  Result :=
    function(const AFolder: string; const AArgs: TArray<string>): TToolResult
    var
      mOutput: string;
    begin
      if AAnswer(AFolder, AArgs, mOutput) then
      begin
        Result := Ended(0, mOutput);
      end
      else
      begin
        Result := Ended(cFatal, mOutput);
      end;
    end;
end;

end.
