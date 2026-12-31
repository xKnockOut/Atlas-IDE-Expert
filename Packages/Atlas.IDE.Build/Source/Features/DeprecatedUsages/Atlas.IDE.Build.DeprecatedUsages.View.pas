/// <summary>Kern des Fensters „Veraltete Aufrufe“ ohne VCL und Open Tools API: Antwort lesen und Argumente
/// bauen.</summary>
/// <remarks>
/// Fenster „Veraltete Aufrufe“ (#568), Kern ohne VCL und Open Tools API: TAtlasDeprecatedUsagesReader liest die
/// Antwort von atlas.server.deprecatedUsages und baut die Argumente des Befehls (Quelltexte des Projekts, dazu die
/// Meldungen W1000, W1001 und W1006 des letzten Builds).</remarks>
unit Atlas.IDE.Build.DeprecatedUsages.View;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.DeprecatedUsages.Contract;

type
  TAtlasDeprecatedUsagesReader = record
  public
    /// <summary>Antwort des Befehls; False bei null oder unlesbarer Antwort.</summary>
    class function FromJson(const AValue: TJSONValue; out AAnswer: TAtlasDeprecatedAnswer): Boolean; static;
    /// <summary>Wie FromJson, aus dem Text der Antwort.</summary>
    class function FromText(const AText: string; out AAnswer: TAtlasDeprecatedAnswer): Boolean; static;
    /// <summary>Argumente des Befehls als JSON-Array; von den Meldungen zählen nur die Nummern „veraltet“.</summary>
    class function Arguments(const AFiles: TArray<string>; const AMessages: TArray<TAtlasCompilerMessage>): string;
      static;
    /// <summary>Ist ACode eine Meldung zu veralteten Symbolen oder Units (W1000, W1001, W1006)?</summary>
    class function IsDeprecatedCode(const ACode: string): Boolean; static;
    /// <summary>Kern für die IDE-Seite: FromText und Arguments.</summary>
    class function Logic: TAtlasDeprecatedLogic; static;
  end;

implementation

uses
  System.StrUtils,
  System.Generics.Collections;

const
  cCodes: array[0..2] of string = ('W1000', 'W1001', 'W1006');

function UsageOf(const AEntry: TJSONObject): TAtlasDeprecatedUsage;
begin
  Result := Default(TAtlasDeprecatedUsage);
  Result.FileName := AEntry.GetValue<string>('file', '');
  Result.Line := AEntry.GetValue<Integer>('line', 0);
  Result.Column := AEntry.GetValue<Integer>('column', 0);
  Result.FromBuild := AEntry.GetValue<string>('source', 'index') = 'build';
end;

function GroupOf(const AEntry: TJSONObject): TAtlasDeprecatedGroup;
var
  mUsages, mEdit: TJSONValue;
  mItem: TJSONValue;
begin
  Result := Default(TAtlasDeprecatedGroup);
  Result.Symbol := AEntry.GetValue<string>('symbol', '');
  Result.Code := AEntry.GetValue<string>('code', '');
  Result.Message := AEntry.GetValue<string>('message', '');
  Result.Replacement := AEntry.GetValue<string>('replacement', '');
  mEdit := AEntry.GetValue('edit');
  Result.Replaceable := AEntry.GetValue<Boolean>('replaceable', False) and (mEdit is TJSONObject);
  if Result.Replaceable then
  begin
    Result.EditJson := mEdit.ToJSON([]);
  end;
  mUsages := AEntry.GetValue('usages');
  if mUsages is TJSONArray then
  begin
    for mItem in TJSONArray(mUsages) do
    begin
      if mItem is TJSONObject then
      begin
        Result.Usages := Result.Usages + [UsageOf(TJSONObject(mItem))];
      end;
    end;
  end;
end;

{ TAtlasDeprecatedUsagesReader }

class function TAtlasDeprecatedUsagesReader.FromJson(const AValue: TJSONValue;
  out AAnswer: TAtlasDeprecatedAnswer): Boolean;
var
  mGroups, mItem: TJSONValue;
begin
  AAnswer := Default(TAtlasDeprecatedAnswer);
  Result := AValue is TJSONObject;
  if not Result then
  begin
    Exit;
  end;
  AAnswer.Summary := TJSONObject(AValue).GetValue<string>('summary', '');
  AAnswer.Files := TJSONObject(AValue).GetValue<Integer>('files', 0);
  AAnswer.Skipped := TJSONObject(AValue).GetValue<Integer>('skipped', 0);
  mGroups := TJSONObject(AValue).GetValue('groups');
  if mGroups is TJSONArray then
  begin
    for mItem in TJSONArray(mGroups) do
    begin
      if mItem is TJSONObject then
      begin
        AAnswer.Groups := AAnswer.Groups + [GroupOf(TJSONObject(mItem))];
      end;
    end;
  end;
end;

class function TAtlasDeprecatedUsagesReader.FromText(const AText: string;
  out AAnswer: TAtlasDeprecatedAnswer): Boolean;
var
  mValue: TJSONValue;
begin
  AAnswer := Default(TAtlasDeprecatedAnswer);
  mValue := nil;
  if AText <> '' then
  begin
    mValue := TJSONObject.ParseJSONValue(AText);
  end;
  try
    Result := FromJson(mValue, AAnswer);
  finally
    mValue.Free;
  end;
end;

class function TAtlasDeprecatedUsagesReader.IsDeprecatedCode(const ACode: string): Boolean;
begin
  Result := MatchText(ACode, cCodes);
end;

class function TAtlasDeprecatedUsagesReader.Arguments(const AFiles: TArray<string>;
  const AMessages: TArray<TAtlasCompilerMessage>): string;
var
  mArguments: TJSONArray;
  mOptions, mMessage: TJSONObject;
  mFiles, mMessages: TJSONArray;
  mFile: string;
  mItem: TAtlasCompilerMessage;
begin
  mArguments := TJSONArray.Create;
  try
    mOptions := TJSONObject.Create;
    mArguments.AddElement(mOptions);
    mFiles := TJSONArray.Create;
    mOptions.AddPair('files', mFiles);
    for mFile in AFiles do
    begin
      mFiles.Add(mFile);
    end;
    mMessages := TJSONArray.Create;
    mOptions.AddPair('messages', mMessages);
    for mItem in AMessages do
    begin
      if not IsDeprecatedCode(mItem.Code) then
      begin
        Continue;
      end;
      mMessage := TJSONObject.Create;
      mMessages.AddElement(mMessage);
      mMessage.AddPair('code', mItem.Code);
      mMessage.AddPair('message', mItem.Text);
      mMessage.AddPair('file', mItem.FileName);
      mMessage.AddPair('line', TJSONNumber.Create(mItem.Line));
      mMessage.AddPair('column', TJSONNumber.Create(mItem.Column));
    end;
    Result := mArguments.ToJSON([]);
  finally
    mArguments.Free;
  end;
end;

class function TAtlasDeprecatedUsagesReader.Logic: TAtlasDeprecatedLogic;
begin
  Result := Default(TAtlasDeprecatedLogic);
  Result.Read := FromText;
  Result.Arguments := Arguments;
end;

end.
