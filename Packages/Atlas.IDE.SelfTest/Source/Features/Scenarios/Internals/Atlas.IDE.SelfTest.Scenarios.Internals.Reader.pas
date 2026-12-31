/// <summary>Szenariodateien lesen: ein Satz je Datei; Fehler machen ein Szenario ungültig, statt den Lauf
/// anzuhalten.</summary>
/// <remarks>
/// Szenariodateien lesen (#3638): je Datei ein Satz (Tests/Ide/Scenarios/*.json), aufgebaut wie
/// schemas/selftest-scenario.schema.json. Ein Fehler hält den Lauf nicht an: Ein Szenario mit Fehler (unbekannter
/// Schlüssel, fehlende Angabe, doppelte Kennung, Vergleich ohne Vorgabe) kommt als Invalid mit Grund, eine unlesbare
/// Datei als ein einziges ungültiges Szenario mit dem Dateinamen als Kennung. Die übrigen Szenarien laufen weiter.
/// Unbekannte Schlüssel gelten als Fehler, damit sich ein Tippfehler („contain“) nicht still als „keine Erwartung“
/// auswirkt. Der Reader prüft nur die Datei; ob ein Prüfpunkt oder Befehl existiert, zeigt sich erst im Lauf. Ohne VCL.
/// </remarks>
unit Atlas.IDE.SelfTest.Scenarios.Internals.Reader;

interface

uses
  Atlas.IDE.SelfTest.Scenarios.Contract;

type
  TAtlasScenarioReader = class
  public const
    /// <summary>Wartezeit auf Prüfpunkte, wenn Satz und Szenario keine nennen.</summary>
    cDefaultTimeoutMs = 5000;
    cMinTimeoutMs = 100;
    cMaxTimeoutMs = 600000;
    /// <summary>Höchste Wartezeit auf „Atlas ist bereit“ (große Projektgruppen indizieren lange).</summary>
    cMaxReadyTimeoutMs = 1800000;
    /// <summary>Kennung des ungültigen Szenarios, das eine unlesbare Datei vertritt: Bereich der Meldung.</summary>
    cFileArea = 'Scenario files';
  public
    /// <summary>Den Satz aus dem Text AText der Datei AFileName (nur für Namen und Zeilen). Nie eine Ausnahme.
    /// </summary>
    class function ReadText(const AText, AFileName: string): TAtlasScenarioSet; static;
    /// <summary>Den Satz aus der Datei AFileName (UTF-8); eine unlesbare Datei ergibt ein ungültiges Szenario.
    /// </summary>
    class function ReadFile(const AFileName: string): TAtlasScenarioSet; static;
    /// <summary>Alle Sätze (*.json) im Ordner AFolder, nach Dateiname geordnet; ohne Ordner leer.</summary>
    class function ReadFolder(const AFolder: string): TArray<TAtlasScenarioSet>; static;
    /// <summary>Namen der Schritte in der Szenariodatei: command, key, waitFor, hold, unload, load, fault,
    /// restart.</summary>
    class function StepKeys: TArray<string>; static;
    /// <summary>Namen der Störungen in der Szenariodatei (server.kill …), in der Reihenfolge von TAtlasFaultKind.
    /// </summary>
    class function FaultNames: TArray<string>; static;
    /// <summary>Gültige Zeichen einer Kennung: Buchstaben, Ziffern, Punkt, Minus und Unterstrich; der erste ein
    /// Buchstabe oder eine Ziffer.</summary>
    class function IsValidId(const AId: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.IOUtils,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.Generics.Defaults,
  Atlas.Text.Files,
  Atlas.Text.Json,
  Atlas.Plugin.Diagnostics.Contract.Faults,
  Atlas.IDE.SelfTest.Scenarios.Internals.Conditions,
  Atlas.IDE.SelfTest.Scenarios.Internals.HangMeter,
  Atlas.IDE.SelfTest.Scenarios.Internals.Keys;

type
  /// <summary>Fehler in einem Szenario; der Text wird sein Grund (Invalid).</summary>
  EScenarioInvalid = class(Exception);

const
  // Texte der Gründe, die ein Szenario ungültig machen (Englisch, für die Verfasser der Dateien).
  cUnknownKey = 'unknown key "%s" in %s';
  cMissing = '"%s" is missing';
  cNotString = '"%s" must be a string';
  cEmptyText = '"%s" must not be empty';
  cNumberRange = '"%s" must be a whole number from %d to %d';
  cNotFlag = '"%s" must be true or false';
  cEqualsList = '"equals" as a list must contain only strings';
  cOneCompare = '"%s" needs exactly one of %s';
  cMustBeTrue = '"%s" must be true';
  cStepKind = 'a step needs exactly one of %s';
  cBadKey = 'unknown key combination "%s" (examples: "Ctrl+Space", "Alt+Enter", "Shift+F10", "Esc")';
  cUnknownFault = 'unknown fault "%s" (known: %s)';
  cModulesObject = '"forEachModule" must be an object';
  cExcludeList = '"exclude" must be a list of strings';
  cWhereModules = '"forEachModule"';
  cWhereFault = 'a %s fault';
  cBadRestart = '"restart" only knows "%s", not "%s"';
  cStepsList = '"steps" must be a list of objects';
  cExpectList = '"expect" must be a list of objects';
  cPlaceObject = '"place" must be an object';
  cPlaceEither = '"place" needs either "line" or "afterText"';
  cPlaceNoColumn = '"place" with "afterText" has no "column"';
  cPlaceNoOccurrence = '"place" with "line" has no "occurrence"';
  cBadId = '"id" "%s" may only contain letters, digits, ".", "-" and "_"';
  cNoExpect = 'a scenario needs at least one expectation ("expect") or "manual": true';
  cWhereScenario = 'a scenario';
  cWhereExpect = 'an expectation';
  cWhereFile = 'the file';
  cWherePlace = '"place"';
  cDuplicate = 'duplicate id "%s"';
  cScenariosList = '"scenarios" must be a list';
  cScenariosObjects = '"scenarios" must contain only objects';
  cNotObject = 'the file is not a JSON object';
  cCannotRead = 'cannot read the file: ';
  cWhereStep = 'a %s step';
  cStepKeys: array[TAtlasScenarioStepKind] of string = ('command', 'key', 'waitFor', 'hold', 'unload', 'load', 'fault',
    'restart');
  cFaultNames: array[TAtlasFaultKind] of string = ('server.kill', 'server.stall', 'provider.throw',
    'module.timerThrow', 'module.timerStall');
  cSetKeys: array[0..6] of string = ('$schema', 'set', 'title', 'project', 'timeoutMs', 'readyTimeoutMs',
    'scenarios');
  cScenarioKeys: array[0..12] of string = ('id', 'title', 'area', 'project', 'file', 'place', 'steps', 'expect',
    'noLogException', 'timeoutMs', 'manual', 'manualText', 'forEachModule');
  cPlaceKeys: array[0..3] of string = ('line', 'column', 'afterText', 'occurrence');
  cExpectKeys: array[0..2] of string = ('probe', 'argument', 'maxMs');
  cWaitKeys: array[0..2] of string = ('waitFor', 'argument', 'timeoutMs');
  cHoldKeys: array[0..2] of string = ('hold', 'argument', 'forMs');
  cUnloadKeys: array[0..1] of string = ('unload', 'package');
  /// <summary>Störungen mit Namen (Quelle oder Funktion) und Anzahl.</summary>
  cNamedFaults = [TAtlasFaultKind.ProviderThrow, TAtlasFaultKind.TimerThrow, TAtlasFaultKind.TimerStall];
  /// <summary>Störungen mit einer Dauer.</summary>
  cLastingFaults = [TAtlasFaultKind.ServerStall, TAtlasFaultKind.TimerStall];
  /// <summary>So viele Aufrufe trifft eine Störung höchstens.</summary>
  cMaxFaultCount = 1000;

/// <summary>Kommt AName in AAllowed vor?</summary>
function IsListed(const AName: string; const AAllowed: array of string): Boolean;
var
  mAllowed: string;
begin
  Result := False;
  for mAllowed in AAllowed do
  begin
    if mAllowed = AName then
    begin
      Result := True;
      Exit;
    end;
  end;
end;

/// <summary>Unbekannter Schlüssel in AObject (weder in AAllowed noch ein Vergleich, wenn ACompares): erster Name,
/// sonst ''.</summary>
function UnknownKey(AObject: TJSONObject; const AAllowed: array of string; ACompares: Boolean): string;
var
  mIndex: Integer;
  mName: string;
  mCompare: TAtlasScenarioCompare;
begin
  Result := '';
  for mIndex := 0 to AObject.Count - 1 do
  begin
    mName := AObject.Pairs[mIndex].JsonString.Value;
    if IsListed(mName, AAllowed) or (ACompares and TAtlasScenarioConditions.TryCompareOf(mName, mCompare)) then
    begin
      Continue;
    end;
    Result := mName;
    Exit;
  end;
end;

/// <summary>Wirft EScenarioInvalid bei einem unbekannten Schlüssel in AObject.</summary>
procedure RejectUnknown(AObject: TJSONObject; const AAllowed: array of string; ACompares: Boolean;
  const AWhere: string);
var
  mName: string;
begin
  mName := UnknownKey(AObject, AAllowed, ACompares);
  if mName <> '' then
  begin
    raise EScenarioInvalid.CreateFmt(cUnknownKey, [mName, AWhere]);
  end;
end;

/// <summary>Zeichenkette AName; ARequired: nicht leer, sonst Fehler; ein falscher Typ ist immer ein Fehler.</summary>
function FieldText(AObject: TJSONObject; const AName: string; ARequired: Boolean): string;
var
  mValue: TJSONValue;
begin
  Result := '';
  mValue := TJsonRead.Value(AObject, AName);
  if mValue = nil then
  begin
    if ARequired then
    begin
      raise EScenarioInvalid.CreateFmt(cMissing, [AName]);
    end;
    Exit;
  end;
  if not TJsonRead.IsString(mValue) then
  begin
    raise EScenarioInvalid.CreateFmt(cNotString, [AName]);
  end;
  Result := TJSONString(mValue).Value;
  if ARequired and (Trim(Result) = '') then
  begin
    raise EScenarioInvalid.CreateFmt(cEmptyText, [AName]);
  end;
end;

/// <summary>Ganze Zahl AName von AMin bis AMax; fehlt sie, gilt ADefault.</summary>
function FieldNumber(AObject: TJSONObject; const AName: string; ADefault, AMin, AMax: Integer): Integer;
var
  mNumber: Int64;
begin
  Result := ADefault;
  if TJsonRead.Value(AObject, AName) = nil then
  begin
    Exit;
  end;
  if not TJsonRead.TryInt64(AObject, AName, mNumber) or (mNumber < AMin) or (mNumber > AMax) then
  begin
    raise EScenarioInvalid.CreateFmt(cNumberRange, [AName, AMin, AMax]);
  end;
  Result := Integer(mNumber);
end;

/// <summary>Ganze Zahl AName von AMin bis AMax; sie muss da sein.</summary>
function RequiredNumber(AObject: TJSONObject; const AName: string; AMin, AMax: Integer): Integer;
begin
  if TJsonRead.Value(AObject, AName) = nil then
  begin
    raise EScenarioInvalid.CreateFmt(cMissing, [AName]);
  end;
  Result := FieldNumber(AObject, AName, AMin, AMin, AMax);
end;

/// <summary>Wahrheitswert AName; fehlt er, gilt ADefault; ein anderer Typ ist ein Fehler.</summary>
function FieldFlag(AObject: TJSONObject; const AName: string; ADefault: Boolean): Boolean;
var
  mValue: TJSONValue;
begin
  Result := ADefault;
  mValue := TJsonRead.Value(AObject, AName);
  if mValue = nil then
  begin
    Exit;
  end;
  if not (mValue is TJSONBool) then
  begin
    raise EScenarioInvalid.CreateFmt(cNotFlag, [AName]);
  end;
  Result := TJSONBool(mValue).AsBoolean;
end;

/// <summary>Der Vergleich in AObject: genau einer der Namen aus TAtlasScenarioConditions.CompareNames.</summary>
function CompareOf(AObject: TJSONObject; out ACompare: TAtlasScenarioCompare): Boolean;
var
  mCompare: TAtlasScenarioCompare;
  mCount: Integer;
begin
  mCount := 0;
  ACompare := TAtlasScenarioCompare.Contains;
  for mCompare := Low(TAtlasScenarioCompare) to High(TAtlasScenarioCompare) do
  begin
    if TJsonRead.Value(AObject, TAtlasScenarioConditions.CompareName(mCompare)) <> nil then
    begin
      ACompare := mCompare;
      Inc(mCount);
    end;
  end;
  Result := mCount = 1;
end;

/// <summary>Vorgabe des Vergleichs „equals“: ein Text oder eine Liste von Texten.</summary>
procedure ReadSame(AObject: TJSONObject; var ACondition: TAtlasScenarioCondition);
const
  cName = 'equals';
var
  mValue: TJSONValue;
  mTexts: TArray<string>;
begin
  mValue := TJsonRead.Value(AObject, cName);
  ACondition.SameList := mValue is TJSONArray;
  if not ACondition.SameList then
  begin
    ACondition.Text := FieldText(AObject, cName, False);
    Exit;
  end;
  mTexts := TJsonRead.Strings(mValue);
  if Length(mTexts) <> TJSONArray(mValue).Count then
  begin
    raise EScenarioInvalid.Create(cEqualsList);
  end;
  ACondition.Texts := mTexts;
end;

/// <summary>Probe, Argument, Vergleich und Vorgabe einer Bedingung; AProbeKey ist der Schlüssel der Kennung des
/// Prüfpunkts.</summary>
function ReadCondition(AObject: TJSONObject; const AProbeKey: string): TAtlasScenarioCondition;
var
  mName: string;
begin
  Result := Default(TAtlasScenarioCondition);
  Result.Probe := FieldText(AObject, AProbeKey, True);
  Result.Argument := FieldText(AObject, 'argument', False);
  if not CompareOf(AObject, Result.Compare) then
  begin
    raise EScenarioInvalid.CreateFmt(cOneCompare, [Result.Probe,
      string.Join(', ', TAtlasScenarioConditions.CompareNames)]);
  end;
  mName := TAtlasScenarioConditions.CompareName(Result.Compare);
  case Result.Compare of
    TAtlasScenarioCompare.Contains, TAtlasScenarioCompare.HasItem:
      Result.Text := FieldText(AObject, mName, True);
    TAtlasScenarioCompare.Same:
      ReadSame(AObject, Result);
    TAtlasScenarioCompare.CountIs, TAtlasScenarioCompare.CountAtLeast, TAtlasScenarioCompare.Below,
      TAtlasScenarioCompare.AtLeast:
      Result.Number := FieldNumber(AObject, mName, 0, 0, MaxInt);
    TAtlasScenarioCompare.IsEmpty, TAtlasScenarioCompare.NotEmpty:
      if not FieldFlag(AObject, mName, False) then
      begin
        raise EScenarioInvalid.CreateFmt(cMustBeTrue, [mName]);
      end;
  end;
end;

/// <summary>Die Art des Schritts in AObject: genau einer der Schlüssel aus cStepKeys muss vorkommen.</summary>
function StepKindOf(AObject: TJSONObject): TAtlasScenarioStepKind;
var
  mKind: TAtlasScenarioStepKind;
  mCount: Integer;
begin
  Result := TAtlasScenarioStepKind.Command;
  mCount := 0;
  for mKind := Low(TAtlasScenarioStepKind) to High(TAtlasScenarioStepKind) do
  begin
    if TJsonRead.Value(AObject, cStepKeys[mKind]) <> nil then
    begin
      Result := mKind;
      Inc(mCount);
    end;
  end;
  if mCount <> 1 then
  begin
    raise EScenarioInvalid.CreateFmt(cStepKind, [string.Join(', ', TAtlasScenarioReader.StepKeys)]);
  end;
end;

/// <summary>Art der Störung mit dem Namen AName; ein unbekannter ist ein Fehler.</summary>
function FaultKindOf(const AName: string): TAtlasFaultKind;
var
  mKind: TAtlasFaultKind;
begin
  for mKind := Low(TAtlasFaultKind) to High(TAtlasFaultKind) do
  begin
    if cFaultNames[mKind] = AName then
    begin
      Result := mKind;
      Exit;
    end;
  end;
  raise EScenarioInvalid.CreateFmt(cUnknownFault, [AName, string.Join(', ', TAtlasScenarioReader.FaultNames)]);
end;

/// <summary>Die Angaben, die zur Störung AKind gehören („fault“ selbst eingeschlossen).</summary>
function FaultKeys(AKind: TAtlasFaultKind): TArray<string>;
begin
  Result := TArray<string>.Create(cStepKeys[TAtlasScenarioStepKind.Fault]);
  if AKind in cNamedFaults then
  begin
    Result := Result + TArray<string>.Create('name', 'count');
  end;
  if AKind in cLastingFaults then
  begin
    Result := Result + TArray<string>.Create('ms');
  end;
end;

/// <summary>Die Störung eines Schritts: Name und Anzahl bzw. Dauer, je nach Art; ohne Anzahl trifft sie einmal.
/// </summary>
function ReadFault(AObject: TJSONObject; const AName: string): TAtlasFault;
begin
  Result := Default(TAtlasFault);
  Result.Kind := FaultKindOf(AName);
  RejectUnknown(AObject, FaultKeys(Result.Kind), False, Format(cWhereFault, [AName]));
  Result.Count := 1;
  if Result.Kind in cNamedFaults then
  begin
    Result.Name := FieldText(AObject, 'name', True);
    Result.Count := FieldNumber(AObject, 'count', 1, 1, cMaxFaultCount);
  end;
  if Result.Kind in cLastingFaults then
  begin
    Result.Ms := RequiredNumber(AObject, 'ms', 1, TAtlasScenarioReader.cMaxTimeoutMs);
  end;
end;

/// <summary>Ein Schritt mit Bedingung: waitFor (mit Zeitgrenze) oder hold (mit Dauer).</summary>
procedure ReadConditionStep(AObject: TJSONObject; ADefaultTimeout: Integer; var AStep: TAtlasScenarioStep);
var
  mWhere: string;
begin
  mWhere := Format(cWhereStep, [cStepKeys[AStep.Kind]]);
  if AStep.Kind = TAtlasScenarioStepKind.WaitFor then
  begin
    RejectUnknown(AObject, cWaitKeys, True, mWhere);
    AStep.TimeoutMs := FieldNumber(AObject, 'timeoutMs', ADefaultTimeout, TAtlasScenarioReader.cMinTimeoutMs,
      TAtlasScenarioReader.cMaxTimeoutMs);
  end
  else
  begin
    RejectUnknown(AObject, cHoldKeys, True, mWhere);
  end;
  AStep.Condition := ReadCondition(AObject, cStepKeys[AStep.Kind]);
  if AStep.Kind = TAtlasScenarioStepKind.Hold then
  begin
    AStep.ForMs := RequiredNumber(AObject, 'forMs', 1, TAtlasScenarioReader.cMaxTimeoutMs);
  end;
end;

/// <summary>Ein Schritt mit einem Namen: Befehl, Taste, Modul, Störung oder Neubeginn der Messung.</summary>
procedure ReadNamedStep(AObject: TJSONObject; var AStep: TAtlasScenarioStep);
var
  mKey: TAtlasScenarioKey;
begin
  AStep.Command := FieldText(AObject, cStepKeys[AStep.Kind], True);
  case AStep.Kind of
    TAtlasScenarioStepKind.Fault:
      AStep.Fault := ReadFault(AObject, AStep.Command);
    TAtlasScenarioStepKind.Unload:
      begin
        RejectUnknown(AObject, cUnloadKeys, False, Format(cWhereStep, [cStepKeys[AStep.Kind]]));
        AStep.WholePackage := FieldFlag(AObject, 'package', False);
      end;
  else
    RejectUnknown(AObject, [cStepKeys[AStep.Kind]], False, Format(cWhereStep, [cStepKeys[AStep.Kind]]));
  end;
  if (AStep.Kind = TAtlasScenarioStepKind.Key) and not TAtlasScenarioKeys.Parse(AStep.Command, mKey) then
  begin
    raise EScenarioInvalid.CreateFmt(cBadKey, [AStep.Command]);
  end;
  if (AStep.Kind = TAtlasScenarioStepKind.Restart) and (AStep.Command <> TAtlasScenarioHangMeter.cProbe) then
  begin
    raise EScenarioInvalid.CreateFmt(cBadRestart, [TAtlasScenarioHangMeter.cProbe, AStep.Command]);
  end;
end;

/// <summary>Ein Schritt: mit Bedingung (waitFor, hold) oder mit einem Namen (alle übrigen).</summary>
function ReadStep(AObject: TJSONObject; ADefaultTimeout: Integer): TAtlasScenarioStep;
begin
  Result := Default(TAtlasScenarioStep);
  Result.Kind := StepKindOf(AObject);
  if Result.Kind in [TAtlasScenarioStepKind.WaitFor, TAtlasScenarioStepKind.Hold] then
  begin
    ReadConditionStep(AObject, ADefaultTimeout, Result);
  end
  else
  begin
    ReadNamedStep(AObject, Result);
  end;
end;

/// <summary>Die Schritte aus dem Array „steps“; fehlt es, gibt es keine.</summary>
function ReadSteps(AObject: TJSONObject; ADefaultTimeout: Integer): TArray<TAtlasScenarioStep>;
var
  mItems: TArray<TJSONObject>;
  mValue: TJSONValue;
  mIndex: Integer;
begin
  Result := nil;
  mValue := TJsonRead.Value(AObject, 'steps');
  if mValue = nil then
  begin
    Exit;
  end;
  mItems := TJsonRead.Objects(AObject, 'steps');
  if not (mValue is TJSONArray) or (Length(mItems) <> TJSONArray(mValue).Count) then
  begin
    raise EScenarioInvalid.Create(cStepsList);
  end;
  SetLength(Result, Length(mItems));
  for mIndex := 0 to High(mItems) do
  begin
    Result[mIndex] := ReadStep(mItems[mIndex], ADefaultTimeout);
  end;
end;

/// <summary>Eine Erwartung: probe, Vergleich und optional maxMs.</summary>
function ReadExpectation(AObject: TJSONObject): TAtlasScenarioExpectation;
begin
  RejectUnknown(AObject, cExpectKeys, True, cWhereExpect);
  Result.Condition := ReadCondition(AObject, 'probe');
  Result.MaxMs := FieldNumber(AObject, 'maxMs', 0, 1, TAtlasScenarioReader.cMaxTimeoutMs);
end;

/// <summary>Die Erwartungen aus dem Array „expect“; fehlt es, gibt es keine.</summary>
function ReadExpectations(AObject: TJSONObject): TArray<TAtlasScenarioExpectation>;
var
  mItems: TArray<TJSONObject>;
  mValue: TJSONValue;
  mIndex: Integer;
begin
  Result := nil;
  mValue := TJsonRead.Value(AObject, 'expect');
  if mValue = nil then
  begin
    Exit;
  end;
  mItems := TJsonRead.Objects(AObject, 'expect');
  if not (mValue is TJSONArray) or (Length(mItems) <> TJSONArray(mValue).Count) then
  begin
    raise EScenarioInvalid.Create(cExpectList);
  end;
  SetLength(Result, Length(mItems));
  for mIndex := 0 to High(mItems) do
  begin
    Result[mIndex] := ReadExpectation(mItems[mIndex]);
  end;
end;

/// <summary>Stelle hinter einem Text: afterText und occurrence; eine Spalte gibt es hier nicht.</summary>
function ReadPlaceAfterText(APlace: TJSONObject): TAtlasScenarioPlace;
begin
  if TJsonRead.Value(APlace, 'column') <> nil then
  begin
    raise EScenarioInvalid.Create(cPlaceNoColumn);
  end;
  Result := Default(TAtlasScenarioPlace);
  Result.Kind := TAtlasScenarioPlaceKind.AfterText;
  Result.Text := FieldText(APlace, 'afterText', True);
  Result.Occurrence := FieldNumber(APlace, 'occurrence', 1, 1, MaxInt);
end;

/// <summary>Stelle nach Zeile und Spalte (ab 1); ein Vorkommen gibt es hier nicht.</summary>
function ReadPlaceAtPosition(APlace: TJSONObject): TAtlasScenarioPlace;
begin
  if TJsonRead.Value(APlace, 'occurrence') <> nil then
  begin
    raise EScenarioInvalid.Create(cPlaceNoOccurrence);
  end;
  Result := Default(TAtlasScenarioPlace);
  Result.Kind := TAtlasScenarioPlaceKind.Position;
  Result.Line := FieldNumber(APlace, 'line', 1, 1, MaxInt);
  Result.Column := FieldNumber(APlace, 'column', 1, 1, MaxInt);
end;

/// <summary>Die Stelle „place“: Zeile und Spalte oder hinter einem Text; fehlt sie, bleibt der Cursor.</summary>
function ReadPlace(AObject: TJSONObject): TAtlasScenarioPlace;
var
  mPlace: TJSONObject;
begin
  Result := Default(TAtlasScenarioPlace);
  if TJsonRead.Value(AObject, 'place') = nil then
  begin
    Exit;
  end;
  mPlace := TJsonRead.Obj(AObject, 'place');
  if mPlace = nil then
  begin
    raise EScenarioInvalid.Create(cPlaceObject);
  end;
  RejectUnknown(mPlace, cPlaceKeys, False, cWherePlace);
  if (TJsonRead.Value(mPlace, 'line') <> nil) = (TJsonRead.Value(mPlace, 'afterText') <> nil) then
  begin
    raise EScenarioInvalid.Create(cPlaceEither);
  end;
  if TJsonRead.Value(mPlace, 'afterText') <> nil then
  begin
    Result := ReadPlaceAfterText(mPlace);
  end
  else
  begin
    Result := ReadPlaceAtPosition(mPlace);
  end;
end;

/// <summary>„forEachModule“: ein Objekt, auf Wunsch mit den ausgenommenen Modulen; fehlt es, bleibt es bei einem
/// Szenario.</summary>
procedure ReadModules(AObject: TJSONObject; var AScenario: TAtlasScenario);
var
  mModules: TJSONObject;
  mExclude: TJSONValue;
begin
  if TJsonRead.Value(AObject, 'forEachModule') = nil then
  begin
    Exit;
  end;
  mModules := TJsonRead.Obj(AObject, 'forEachModule');
  if mModules = nil then
  begin
    raise EScenarioInvalid.Create(cModulesObject);
  end;
  RejectUnknown(mModules, ['exclude'], False, cWhereModules);
  AScenario.ForEachModule := True;
  mExclude := TJsonRead.Value(mModules, 'exclude');
  if mExclude = nil then
  begin
    Exit;
  end;
  AScenario.ExcludedModules := TJsonRead.Strings(mExclude);
  if not (mExclude is TJSONArray) or (Length(AScenario.ExcludedModules) <> TJSONArray(mExclude).Count) then
  begin
    raise EScenarioInvalid.Create(cExcludeList);
  end;
end;

/// <summary>Kennung, Titel und Bereich aus AObject und die Prüfung auf unbekannte Schlüssel; Fehler als
/// EScenarioInvalid. Sie stehen vorn, damit ein Szenario mit Fehler im Rest unter seinem Namen erscheint.</summary>
procedure ReadScenarioHead(AObject: TJSONObject; var AScenario: TAtlasScenario);
begin
  AScenario.Id := FieldText(AObject, 'id', True);
  if not TAtlasScenarioReader.IsValidId(AScenario.Id) then
  begin
    raise EScenarioInvalid.CreateFmt(cBadId,
      [AScenario.Id]);
  end;
  AScenario.Title := FieldText(AObject, 'title', True);
  AScenario.Area := FieldText(AObject, 'area', True);
  RejectUnknown(AObject, cScenarioKeys, False, cWhereScenario);
end;

/// <summary>Project, Zeitgrenze, Handschritt, Datei, Stelle, Schritte und Erwartungen aus AObject; Fehler als
/// EScenarioInvalid. AScenario trägt die Vorgaben des Satzes.</summary>
procedure ReadScenarioBody(AObject: TJSONObject; var AScenario: TAtlasScenario);
begin
  if TJsonRead.Value(AObject, 'project') <> nil then
  begin
    AScenario.Project := FieldText(AObject, 'project', True);
  end;
  AScenario.TimeoutMs := FieldNumber(AObject, 'timeoutMs', AScenario.TimeoutMs, TAtlasScenarioReader.cMinTimeoutMs,
    TAtlasScenarioReader.cMaxTimeoutMs);
  AScenario.Manual := FieldFlag(AObject, 'manual', False);
  AScenario.ManualText := FieldText(AObject, 'manualText', AScenario.Manual);
  AScenario.NoLogException := FieldFlag(AObject, 'noLogException', True);
  AScenario.FileName := FieldText(AObject, 'file', not AScenario.Manual);
  ReadModules(AObject, AScenario);
  AScenario.Place := ReadPlace(AObject);
  AScenario.Steps := ReadSteps(AObject, AScenario.TimeoutMs);
  AScenario.Expectations := ReadExpectations(AObject);
  if not AScenario.Manual and (Length(AScenario.Expectations) = 0) then
  begin
    raise EScenarioInvalid.Create(cNoExpect);
  end;
end;

/// <summary>Steht vor Stelle APos in AText der Schlüssel "id" mit Doppelpunkt (Leerraum dazwischen erlaubt)?
/// </summary>
function IsIdKeyBefore(const AText: string; APos: Integer): Boolean;
var
  mBefore: string;
begin
  mBefore := TrimRight(Copy(AText, 1, APos - 1));
  Result := mBefore.EndsWith(':');
  if Result then
  begin
    mBefore := TrimRight(Copy(mBefore, 1, Length(mBefore) - 1));
    Result := mBefore.EndsWith('"id"');
  end;
end;

/// <summary>Zeile (ab 1) der Stelle APos in AText.</summary>
function LineAt(const AText: string; APos: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := 1;
  for mIndex := 1 to APos - 1 do
  begin
    if AText[mIndex] = #10 then
    begin
      Inc(Result);
    end;
  end;
end;

/// <summary>Zeile (ab 1) der Kennung AId hinter "id": in AText ab Stelle AFrom; danach steht AFrom hinter dem Fund,
/// damit eine doppelte Kennung ihre eigene Zeile bekommt. 0, wenn nichts gefunden wird.</summary>
function LineOfId(const AText, AId: string; var AFrom: Integer): Integer;
var
  mPattern: string;
  mFound: Integer;
begin
  Result := 0;
  mPattern := '"' + AId + '"';
  mFound := Pos(mPattern, AText, AFrom);
  while mFound > 0 do
  begin
    if IsIdKeyBefore(AText, mFound) then
    begin
      AFrom := mFound + Length(mPattern);
      Result := LineAt(AText, mFound);
      Exit;
    end;
    mFound := Pos(mPattern, AText, mFound + 1);
  end;
end;

/// <summary>Das Szenario in AObject; ein Fehler macht es ungültig (Invalid), die Kennung bleibt, soweit
/// lesbar.</summary>
function ReadScenario(AObject: TJSONObject; const ASet: TAtlasScenarioSet; AIndex: Integer;
  const AText: string; var AFrom: Integer): TAtlasScenario;
begin
  Result := Default(TAtlasScenario);
  Result.Project := ASet.Project;
  Result.TimeoutMs := ASet.TimeoutMs;
  Result.ReadyTimeoutMs := ASet.ReadyTimeoutMs;
  Result.SourceFile := ASet.SourceFile;
  try
    ReadScenarioHead(AObject, Result);
    ReadScenarioBody(AObject, Result);
  except
    on mError: EScenarioInvalid do
    begin
      Result.Invalid := mError.Message;
    end;
  end;
  if Result.Id = '' then
  begin
    Result.Id := Format('scenario-%d', [AIndex + 1]);
  end;
  if Result.Title = '' then
  begin
    Result.Title := Result.Id;
  end;
  if Result.Area = '' then
  begin
    Result.Area := TAtlasScenarioReader.cFileArea;
  end;
  Result.SourceLine := LineOfId(AText, Result.Id, AFrom);
end;

/// <summary>Ein ungültiges Szenario, das die Datei vertritt: Kennung der Dateiname, Grund AReason.</summary>
function FileProblem(const AFileName, AReason: string): TAtlasScenario;
begin
  Result := Default(TAtlasScenario);
  Result.Id := ExtractFileName(AFileName);
  Result.Title := ExtractFileName(AFileName);
  Result.Area := TAtlasScenarioReader.cFileArea;
  Result.Invalid := AReason;
  Result.SourceFile := AFileName;
  Result.SourceLine := 1;
  Result.TimeoutMs := TAtlasScenarioReader.cDefaultTimeoutMs;
end;

/// <summary>Kopf des Satzes aus AObject (Kennung, Titel, Projekt, Zeitgrenzen); Fehler als EScenarioInvalid.
/// </summary>
procedure ReadSetHead(AObject: TJSONObject; var ASet: TAtlasScenarioSet);
begin
  RejectUnknown(AObject, cSetKeys, False, cWhereFile);
  if TJsonRead.Value(AObject, 'set') <> nil then
  begin
    ASet.Id := FieldText(AObject, 'set', True);
  end;
  if TJsonRead.Value(AObject, 'title') <> nil then
  begin
    ASet.Title := FieldText(AObject, 'title', True);
  end;
  ASet.Project := FieldText(AObject, 'project', False);
  ASet.TimeoutMs := FieldNumber(AObject, 'timeoutMs', TAtlasScenarioReader.cDefaultTimeoutMs,
    TAtlasScenarioReader.cMinTimeoutMs, TAtlasScenarioReader.cMaxTimeoutMs);
  ASet.ReadyTimeoutMs := FieldNumber(AObject, 'readyTimeoutMs', 0, TAtlasScenarioReader.cMinTimeoutMs,
    TAtlasScenarioReader.cMaxReadyTimeoutMs);
end;

/// <summary>Zweites und weitere Vorkommen einer Kennung im Satz ungültig machen.</summary>
procedure RejectDuplicates(var AScenarios: TArray<TAtlasScenario>);
var
  mIndex, mBefore: Integer;
begin
  for mIndex := 1 to High(AScenarios) do
  begin
    for mBefore := 0 to mIndex - 1 do
    begin
      if (AScenarios[mIndex].Invalid = '') and (AScenarios[mBefore].Id = AScenarios[mIndex].Id) then
      begin
        AScenarios[mIndex].Invalid := Format(cDuplicate, [AScenarios[mIndex].Id]);
        Break;
      end;
    end;
  end;
end;

/// <summary>Die Szenarien des Satzes aus dem Array „scenarios“ von ARoot.</summary>
procedure ReadScenarios(ARoot: TJSONObject; var ASet: TAtlasScenarioSet; const AText: string);
var
  mValue: TJSONValue;
  mItems: TArray<TJSONObject>;
  mIndex, mFrom: Integer;
begin
  mValue := TJsonRead.Value(ARoot, 'scenarios');
  if not (mValue is TJSONArray) then
  begin
    raise EScenarioInvalid.Create(cScenariosList);
  end;
  mItems := TJsonRead.Objects(ARoot, 'scenarios');
  if Length(mItems) <> TJSONArray(mValue).Count then
  begin
    raise EScenarioInvalid.Create(cScenariosObjects);
  end;
  SetLength(ASet.Scenarios, Length(mItems));
  mFrom := 1;
  for mIndex := 0 to High(mItems) do
  begin
    ASet.Scenarios[mIndex] := ReadScenario(mItems[mIndex], ASet, mIndex, AText, mFrom);
  end;
  RejectDuplicates(ASet.Scenarios);
end;

{ TAtlasScenarioReader }

class function TAtlasScenarioReader.ReadText(const AText, AFileName: string): TAtlasScenarioSet;
var
  mRoot: TJSONObject;
begin
  Result := Default(TAtlasScenarioSet);
  Result.SourceFile := AFileName;
  Result.Id := ChangeFileExt(ExtractFileName(AFileName), '');
  Result.TimeoutMs := cDefaultTimeoutMs;
  mRoot := TJsonRead.ParseObject(AText);
  if mRoot = nil then
  begin
    Result.Scenarios := [FileProblem(AFileName, cNotObject)];
    Exit;
  end;
  try
    try
      ReadSetHead(mRoot, Result);
      ReadScenarios(mRoot, Result, AText);
    except
      on mError: EScenarioInvalid do
      begin
        Result.Scenarios := [FileProblem(AFileName, mError.Message)];
      end;
    end;
  finally
    mRoot.Free;
  end;
  if Result.Title = '' then
  begin
    Result.Title := Result.Id;
  end;
end;

class function TAtlasScenarioReader.ReadFile(const AFileName: string): TAtlasScenarioSet;
var
  mText: string;
begin
  try
    mText := TFile.ReadAllText(AFileName, TEncoding.UTF8);
  except
    on mError: Exception do
    begin
      if not TTextFiles.IsFileError(mError) then
      begin
        raise;
      end;
      Result := Default(TAtlasScenarioSet);
      Result.SourceFile := AFileName;
      Result.Id := ChangeFileExt(ExtractFileName(AFileName), '');
      Result.Title := Result.Id;
      Result.TimeoutMs := cDefaultTimeoutMs;
      Result.Scenarios := [FileProblem(AFileName, cCannotRead + mError.Message)];
      Exit;
    end;
  end;
  Result := ReadText(mText, AFileName);
end;

class function TAtlasScenarioReader.ReadFolder(const AFolder: string): TArray<TAtlasScenarioSet>;
var
  mFiles: TArray<string>;
  mIndex: Integer;
begin
  Result := nil;
  if not TDirectory.Exists(AFolder) then
  begin
    Exit;
  end;
  mFiles := TDirectory.GetFiles(AFolder, '*.json');
  TArray.Sort<string>(mFiles, TComparer<string>.Construct(
    function(const ALeft, ARight: string): Integer
    begin
      Result := CompareStr(ALeft, ARight);
    end));
  SetLength(Result, Length(mFiles));
  for mIndex := 0 to High(mFiles) do
  begin
    Result[mIndex] := ReadFile(mFiles[mIndex]);
  end;
end;

class function TAtlasScenarioReader.StepKeys: TArray<string>;
var
  mKind: TAtlasScenarioStepKind;
begin
  Result := nil;
  SetLength(Result, Ord(High(TAtlasScenarioStepKind)) + 1);
  for mKind := Low(TAtlasScenarioStepKind) to High(TAtlasScenarioStepKind) do
  begin
    Result[Ord(mKind)] := cStepKeys[mKind];
  end;
end;

class function TAtlasScenarioReader.FaultNames: TArray<string>;
var
  mKind: TAtlasFaultKind;
begin
  Result := nil;
  SetLength(Result, Ord(High(TAtlasFaultKind)) + 1);
  for mKind := Low(TAtlasFaultKind) to High(TAtlasFaultKind) do
  begin
    Result[Ord(mKind)] := cFaultNames[mKind];
  end;
end;

class function TAtlasScenarioReader.IsValidId(const AId: string): Boolean;
var
  mIndex: Integer;
begin
  Result := AId <> '';
  for mIndex := 1 to Length(AId) do
  begin
    if not (CharInSet(AId[mIndex], ['0'..'9', 'A'..'Z', 'a'..'z']) or
      ((mIndex > 1) and CharInSet(AId[mIndex], ['.', '-', '_']))) then
    begin
      Result := False;
      Exit;
    end;
  end;
end;

end.
