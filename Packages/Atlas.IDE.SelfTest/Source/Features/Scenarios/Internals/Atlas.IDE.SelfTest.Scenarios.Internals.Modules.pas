/// <summary>Aus einem Szenario mit „forEachModule“ je Modul der laufenden IDE eins machen.</summary>
/// <remarks>
/// „Entladen“ (#3926) prüft jedes Modul gleich, aber welche es gibt, weiß erst die laufende IDE. Das Szenario steht
/// deshalb einmal in der Datei, mit {module} statt der Kennung; Expand macht daraus je Modul eins mit eigener Kennung
/// („unload.atlas.notes“), damit Fenster und Bericht jedes Modul einzeln nennen. Ohne VCL.</remarks>
unit Atlas.IDE.SelfTest.Scenarios.Internals.Modules;

interface

uses
  Atlas.IDE.SelfTest.Scenarios.Contract;

type
  TAtlasScenarioModules = class
  public const
    /// <summary>Steht in Titel, Handtext, Befehlen, Bedingungen und Erwartungen für die Kennung des Moduls.</summary>
    cPlaceholder = '{module}';
    /// <summary>Grund, wenn „forEachModule“ kein Modul trifft.</summary>
    cNoModules = 'no module to run this for: Atlas offers none that can be unloaded, or all are excluded';
  public
    /// <summary>AScenarios, in denen jedes mit ForEachModule durch eins je Modul aus AModules ersetzt ist (ohne seine
    /// ausgenommenen). Trifft es keines, bleibt es einmal und ist ungültig (cNoModules).</summary>
    class function Expand(const AScenarios: TArray<TAtlasScenario>; const AModules: TArray<string>):
      TArray<TAtlasScenario>; static;
  end;

implementation

uses
  System.SysUtils;

/// <summary>AText mit der Kennung AModule statt des Platzhalters.</summary>
function Filled(const AText, AModule: string): string;
begin
  Result := StringReplace(AText, TAtlasScenarioModules.cPlaceholder, AModule, [rfReplaceAll]);
end;

/// <summary>Ist AModule in AExcluded (ohne Groß- und Kleinschreibung)?</summary>
function IsExcluded(const AModule: string; const AExcluded: TArray<string>): Boolean;
var
  mExcluded: string;
begin
  Result := False;
  for mExcluded in AExcluded do
  begin
    Result := Result or SameText(mExcluded, AModule);
  end;
end;

/// <summary>Setzt AModule in Argument und Vorgabe der Bedingung ein.</summary>
procedure FillCondition(var ACondition: TAtlasScenarioCondition; const AModule: string);
var
  mIndex: Integer;
begin
  ACondition.Argument := Filled(ACondition.Argument, AModule);
  ACondition.Text := Filled(ACondition.Text, AModule);
  // Copy: Die Szenarien der übrigen Module teilen sich sonst das Array.
  ACondition.Texts := Copy(ACondition.Texts);
  for mIndex := 0 to High(ACondition.Texts) do
  begin
    ACondition.Texts[mIndex] := Filled(ACondition.Texts[mIndex], AModule);
  end;
end;

/// <summary>Das Szenario AScenario für das Modul AModule.</summary>
function ForModule(const AScenario: TAtlasScenario; const AModule: string): TAtlasScenario;
var
  mIndex: Integer;
begin
  Result := AScenario;
  Result.ForEachModule := False;
  Result.Id := AScenario.Id + '.' + AModule;
  Result.Title := Filled(AScenario.Title, AModule);
  Result.ManualText := Filled(AScenario.ManualText, AModule);
  Result.Steps := Copy(AScenario.Steps);
  for mIndex := 0 to High(Result.Steps) do
  begin
    Result.Steps[mIndex].Command := Filled(Result.Steps[mIndex].Command, AModule);
    FillCondition(Result.Steps[mIndex].Condition, AModule);
  end;
  Result.Expectations := Copy(AScenario.Expectations);
  for mIndex := 0 to High(Result.Expectations) do
  begin
    FillCondition(Result.Expectations[mIndex].Condition, AModule);
  end;
end;

/// <summary>AScenario je Modul; trifft es keines, bleibt es ungültig stehen.</summary>
function PerModule(const AScenario: TAtlasScenario; const AModules: TArray<string>): TArray<TAtlasScenario>;
var
  mModule: string;
  mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AModules));
  mCount := 0;
  for mModule in AModules do
  begin
    if not IsExcluded(mModule, AScenario.ExcludedModules) then
    begin
      Result[mCount] := ForModule(AScenario, mModule);
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
  if mCount = 0 then
  begin
    SetLength(Result, 1);
    Result[0] := AScenario;
    Result[0].Invalid := TAtlasScenarioModules.cNoModules;
  end;
end;

{ TAtlasScenarioModules }

class function TAtlasScenarioModules.Expand(const AScenarios: TArray<TAtlasScenario>; const AModules: TArray<string>):
  TArray<TAtlasScenario>;
var
  mScenario: TAtlasScenario;
begin
  Result := nil;
  for mScenario in AScenarios do
  begin
    if mScenario.ForEachModule and (mScenario.Invalid = '') then
    begin
      Result := Result + PerModule(mScenario, AModules);
    end
    else
    begin
      Result := Result + TArray<TAtlasScenario>.Create(mScenario);
    end;
  end;
end;

end.
