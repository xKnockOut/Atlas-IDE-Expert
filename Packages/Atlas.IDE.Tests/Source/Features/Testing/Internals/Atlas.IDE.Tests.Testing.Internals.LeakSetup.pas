/// <summary>Dialog „Leckprüfung einrichten …“ ohne VCL: Antwort lesen, Stand und Varianten bestimmen, Symbole
/// einfügen.</summary>
/// <remarks>
/// Dialog „Leckprüfung einrichten …“ (#1880) ohne VCL und Open Tools API: die
/// Antwort von atlas.server.leakSetup lesen, daraus die Zeilen des Stands
/// (✓/✗ je Punkt) und die möglichen Varianten bestimmen, den Plan lesen und
/// die fehlenden Symbole in DCC_Define der Konfiguration Debug einfügen.
/// Texte setzt die Oberfläche je Zeilenart ein.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.LeakSetup;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Tests.Testing.Contract.LeakSetup;

type
  /// <summary>Plan aus der Antwort mit zweitem Argument.</summary>
  TAtlasLeakSetupPlan = record
    Choice: TAtlasLeakChoice;
    FileReport: Boolean;
    /// <summary>WorkspaceEdit als JSON-Text.</summary>
    EditJson: string;
    Defines: TArray<string>;
    CopyDll: Boolean;
    Empty: Boolean;
    /// <summary>False ohne „plan“ in AJson.</summary>
    class function FromJson(const AJson: string; out APlan: TAtlasLeakSetupPlan): Boolean; static;
  end;

  TAtlasLeakSetup = class
  public const
    cCommand = 'atlas.server.leakSetup';
    cDebugConfiguration = 'Debug';
    cDefineOption = 'DCC_Define';
    cChoiceNames: array[TAtlasLeakChoice] of string = ('none', 'fastmm4', 'fastmm5');
  private
    /// <summary>Stand der Leckprüfung aus dem JSON-Objekt AObject der Antwort.</summary>
    class function InfoFromObject(AObject: TJSONObject): TAtlasLeakSetupInfo; static;
  public
    /// <summary>Stand aus der Antwort AJson; False ohne „mainSource“.</summary>
    class function InfoFromJson(const AJson: string; out AInfo: TAtlasLeakSetupInfo): Boolean; static;
    /// <summary>Argumente: [uri] bzw. mit Wunsch [uri, {manager, fileReport}].</summary>
    class function ArgumentsJson(const AProject: string; AWithPlan: Boolean; AChoice: TAtlasLeakChoice;
      AFileReport: Boolean): string; static;
    /// <summary>ARaw (DCC_Define ohne Erbe, durch ; getrennt) mit den fehlenden AAdd; ein $(DCC_Define) bleibt
    /// hinten.</summary>
    class function WithDefines(const ARaw: string; const AAdd: TArray<string>): string; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.StrUtils,
  Atlas.Text.Json,
  Atlas.Plugin.Lsp.Uris;

function ChoiceOf(const AName: string): TAtlasLeakChoice;
var
  mChoice: TAtlasLeakChoice;
begin
  for mChoice := Low(TAtlasLeakChoice) to High(TAtlasLeakChoice) do
  begin
    if SameText(AName, TAtlasLeakSetup.cChoiceNames[mChoice]) then
    begin
      Exit(mChoice);
    end;
  end;
  Result := TAtlasLeakChoice.Simple;
end;

function SourceOf(AObject: TJSONObject): TAtlasLeakSource;
begin
  Result := Default(TAtlasLeakSource);
  Result.FileName := TJsonRead.Text(AObject, 'file');
  Result.Version := TJsonRead.Text(AObject, 'version');
  Result.OptionsFile := TJsonRead.Text(AObject, 'optionsFile');
end;

{ TAtlasLeakSetupInfo }

{ TAtlasLeakSetupPlan }

class function TAtlasLeakSetupPlan.FromJson(const AJson: string; out APlan: TAtlasLeakSetupPlan): Boolean;
var
  mValue: TJSONValue;
  mPlan: TJSONObject;
  mItem: TJSONValue;
begin
  APlan := Default(TAtlasLeakSetupPlan);
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    mPlan := nil;
    if mValue is TJSONObject then
    begin
      mPlan := TJsonRead.Obj(TJSONObject(mValue), 'plan');
    end;
    Result := mPlan <> nil;
    if not Result then
    begin
      Exit;
    end;
    APlan.Choice := ChoiceOf(TJsonRead.Text(mPlan, 'manager'));
    APlan.FileReport := TJsonRead.Flag(mPlan, 'fileReport');
    if mPlan.GetValue('edit') <> nil then
    begin
      APlan.EditJson := mPlan.GetValue('edit').ToJSON;
    end;
    if mPlan.GetValue('defines') is TJSONArray then
    begin
      for mItem in TJSONArray(mPlan.GetValue('defines')) do
      begin
        APlan.Defines := APlan.Defines + [mItem.Value];
      end;
    end;
    APlan.CopyDll := TJsonRead.Flag(mPlan, 'copyDll');
    APlan.Empty := TJsonRead.Flag(mPlan, 'empty');
  finally
    mValue.Free;
  end;
end;

{ TAtlasLeakSetup }

class function TAtlasLeakSetup.ArgumentsJson(const AProject: string; AWithPlan: Boolean; AChoice: TAtlasLeakChoice;
  AFileReport: Boolean): string;
var
  mArguments: TJSONArray;
  mWish: TJSONObject;
begin
  mArguments := TJSONArray.Create;
  try
    mArguments.Add(TLspUris.FromPath(AProject));
    if AWithPlan then
    begin
      mWish := TJSONObject.Create;
      mWish.AddPair('manager', cChoiceNames[AChoice]);
      mWish.AddPair('fileReport', TJSONBool.Create(AFileReport));
      mArguments.AddElement(mWish);
    end;
    Result := mArguments.ToJSON;
  finally
    mArguments.Free;
  end;
end;

class function TAtlasLeakSetup.WithDefines(const ARaw: string; const AAdd: TArray<string>): string;
var
  mItems, mKept: TArray<string>;
  mItem, mAdd: string;
  mInherited: Boolean;
begin
  mItems := ARaw.Split([';']);
  mKept := nil;
  mInherited := False;
  for mItem in mItems do
  begin
    if SameText(Trim(mItem), '$(DCC_Define)') then
    begin
      mInherited := True;
    end
    else if Trim(mItem) <> '' then
    begin
      mKept := mKept + [Trim(mItem)];
    end;
  end;
  for mAdd in AAdd do
  begin
    if IndexText(mAdd, mKept) < 0 then
    begin
      mKept := mKept + [mAdd];
    end;
  end;
  if mInherited then
  begin
    mKept := mKept + ['$(DCC_Define)'];
  end;
  Result := string.Join(';', mKept);
end;
class function TAtlasLeakSetup.InfoFromJson(const AJson: string; out AInfo: TAtlasLeakSetupInfo): Boolean;
var
  mValue: TJSONValue;
begin
  AInfo := Default(TAtlasLeakSetupInfo);
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    Result := (mValue is TJSONObject) and (TJSONObject(mValue).GetValue('mainSource') is TJSONString);
    if Result then
    begin
      AInfo := InfoFromObject(TJSONObject(mValue));
    end;
  finally
    mValue.Free;
  end;
end;

class function TAtlasLeakSetup.InfoFromObject(AObject: TJSONObject): TAtlasLeakSetupInfo;
var
  mUses, mReport, mDll: TJSONObject;
begin
  Result := Default(TAtlasLeakSetupInfo);
  Result.Project := TJsonRead.Text(AObject, 'project');
  Result.MainSource := TJsonRead.Text(AObject, 'mainSource');
  Result.Platform := TJsonRead.Text(AObject, 'platform');
  Result.IsPackage := TJsonRead.Flag(AObject, 'isPackage');
  Result.IsTestProject := TJsonRead.Flag(AObject, 'isTestProject');
  Result.LeakMonitor := TJsonRead.Text(AObject, 'leakMonitor');
  Result.HasUses := TJsonRead.Flag(AObject, 'hasUses');
  Result.HasMainBlock := TJsonRead.Flag(AObject, 'hasMainBlock');
  Result.Sources[TAtlasLeakChoice.FastMM4] := SourceOf(TJsonRead.Obj(AObject, 'fastmm4'));
  Result.Sources[TAtlasLeakChoice.FastMM5] := SourceOf(TJsonRead.Obj(AObject, 'fastmm5'));
  mUses := TJsonRead.Obj(AObject, 'uses');
  Result.UsesManager := ChoiceOf(TJsonRead.Text(mUses, 'manager'));
  Result.UsesFirst := TJsonRead.Flag(mUses, 'first');
  Result.UsesDebugOnly := TJsonRead.Flag(mUses, 'debugOnly');
  mReport := TJsonRead.Obj(AObject, 'report');
  Result.ReportLine := TJsonRead.Int(mReport, 'line');
  Result.ReportDebugOnly := TJsonRead.Flag(mReport, 'debugOnly');
  Result.DebugDefine := TJsonRead.Flag(AObject, 'debugDefine');
  Result.FileReport := TJsonRead.Flag(AObject, 'fileReport');
  mDll := TJsonRead.Obj(AObject, 'dll');
  Result.DllName := TJsonRead.Text(mDll, 'name');
  Result.DllFile := TJsonRead.Text(mDll, 'file');
  Result.DllSource := TJsonRead.Text(mDll, 'source');
  Result.DllTarget := TJsonRead.Text(mDll, 'target');
end;

end.
