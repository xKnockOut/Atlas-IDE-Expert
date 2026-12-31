/// <summary>Befund des sauberen Neubaus: Antwort des Servers lesen, .dcu auswählen, Grund und Rückfrage
/// bilden.</summary>
/// <remarks>
/// Befund des sauberen Neubaus (#569): was der Server zu einem Projekt sagt (Befehl atlas.server.buildFingerprint), und
/// alles, was sich daraus ohne IDE berechnen lässt: die Argumente der Frage, der gelesene Befund, der Grund in einem
/// Satz, die .dcu, die weg dürfen, und der Text der Rückfrage. Zustand und Ablauf hält
/// Atlas.IDE.Build.Rebuild.Providers.Service.</remarks>
unit Atlas.IDE.Build.Rebuild.Internals.Advice;

interface

uses
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Rebuild.Contract;

type
  /// <summary>Eine Änderung aus der Antwort des Servers.</summary>
  TAtlasRebuildChange = record
    Kind: string;
    Name: string;
    Before: string;
    After: string;
  end;

  /// <summary>Befund des Servers: was neu zu übersetzen ist und warum.</summary>
  TAtlasRebuildAdvice = record
    Scope: TAtlasRebuildScope;
    Units: TArray<string>;
    Changes: TArray<TAtlasRebuildChange>;
    /// <summary>Zahl aller Änderungen (Changes nennt nur die ersten).</summary>
    ChangeCount: Integer;
    /// <summary>Units mit Quelltext (nur bei „All“); nur deren .dcu dürfen weg.</summary>
    SourceUnits: TArray<string>;
    /// <summary>Der Server hat sourceUnits geschickt (ab 2.5.0); ohne Liste löscht der Dienst bei „All“ nichts.
    /// </summary>
    HasSourceUnits: Boolean;
    /// <summary>Kennzeichnet den Befund; ein „Nein“ des Benutzers gilt nur für ihn.</summary>
    function Signature: string;
  end;

  /// <summary>Rechnung über Befunde; ohne eigenen Zustand.</summary>
  TAtlasRebuildAdvices = class
  public
    /// <summary>Argumente des Serverbefehls: [{"project", "config", "platform", "compiler", "mode"}].</summary>
    class function Arguments(const AProject: TAtlasCompileProject; const ACompiler: string; AStore: Boolean): string;
      static;
    /// <summary>Befund aus der Antwort; False bei leerer oder unlesbarer Antwort, bei „pending“ (Graph fehlt) und bei
    /// einem Stand, den der Server nicht kennt.</summary>
    class function ReadAdvice(const AAnswer: string; out AAdvice: TAtlasRebuildAdvice): Boolean; static;
    /// <summary>Grund in einem Satz: die ersten Änderungen, dann „und n weitere“.</summary>
    class function Reason(const AAdvice: TAtlasRebuildAdvice): string; static;
    /// <summary>Die .dcu aus ADcus, die laut AAdvice zu löschen sind (bei „All“ die der Units mit Quelltext, ohne
    /// deren Liste keine; sonst die der genannten Units); nie eine andere Datei.</summary>
    class function Select(const ADcus: TArray<string>; const AAdvice: TAtlasRebuildAdvice): TArray<string>; static;
    /// <summary>Rückfrage: Grund, Umfang, Zahl der zu löschenden .dcu (ADcus, schon ausgewählt) und ihre Ordner.
    /// </summary>
    class function Question(const AAdvice: TAtlasRebuildAdvice; const ADcus: TArray<string>): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Text.PathKeys,
  Atlas.IDE.Build.Rebuild.Internals.Texts;

const
  cMaxReasons = 3;
  cDcuExtension = '.dcu';

function ScopeOf(const AName: string): TAtlasRebuildScope;
begin
  Result := TAtlasRebuildScope.None;
  if SameText(AName, 'all') then
  begin
    Result := TAtlasRebuildScope.All;
  end
  else if SameText(AName, 'units') then
  begin
    Result := TAtlasRebuildScope.Units;
  end;
end;

function ReadChange(AValue: TJSONValue; out AChange: TAtlasRebuildChange): Boolean;
var
  mObject: TJSONObject;
begin
  AChange := Default(TAtlasRebuildChange);
  mObject := TJsonRead.AsObject(AValue);
  Result := mObject <> nil;
  if Result then
  begin
    AChange.Kind := TJsonRead.Text(mObject, 'kind');
    AChange.Name := TJsonRead.Text(mObject, 'name');
    AChange.Before := TJsonRead.Text(mObject, 'before');
    AChange.After := TJsonRead.Text(mObject, 'after');
  end;
end;

{$SCOPEDENUMS ON}
type
  /// <summary>Art einer Änderung, wie sie der Server nennt.</summary>
  TChangeKind = (Compiler, Defines, SearchPaths, Setting, FileAdded, FileRemoved, FileChanged);
{$SCOPEDENUMS OFF}

const
  cKindNames: array[TChangeKind] of string = ('compiler', 'defines', 'searchPaths', 'setting', 'fileAdded',
    'fileRemoved', 'fileChanged');

function KindOf(const AName: string): TChangeKind;
var
  mKind: TChangeKind;
begin
  Result := TChangeKind.FileChanged;
  for mKind := Low(TChangeKind) to High(TChangeKind) do
  begin
    if cKindNames[mKind] = AName then
    begin
      Result := mKind;
    end;
  end;
end;

function DefineText(const AChange: TAtlasRebuildChange): string;
begin
  if AChange.After <> '' then
  begin
    Result := TAtlasRebuildTexts.Fmt(TAtlasRebuildTextId.ReasonDefineAdded, [AChange.Name]);
  end
  else
  begin
    Result := TAtlasRebuildTexts.Fmt(TAtlasRebuildTextId.ReasonDefineRemoved, [AChange.Name]);
  end;
end;

function ChangeText(const AChange: TAtlasRebuildChange): string;
var
  mFile: string;
begin
  // Der Pfad kommt vom Server mit \ (Windows); Dateiname ohne Ordner.
  mFile := Copy(AChange.Name, LastDelimiter('\/', AChange.Name) + 1, MaxInt);
  case KindOf(AChange.Kind) of
    TChangeKind.Compiler:
      Result := TAtlasRebuildTexts.Fmt(TAtlasRebuildTextId.ReasonCompiler, [AChange.Before, AChange.After]);
    TChangeKind.Defines:
      Result := DefineText(AChange);
    TChangeKind.SearchPaths:
      Result := TAtlasRebuildTexts.Text(TAtlasRebuildTextId.ReasonSearchPaths);
    TChangeKind.Setting:
      Result := TAtlasRebuildTexts.Fmt(TAtlasRebuildTextId.ReasonSetting, [AChange.Name, AChange.Before,
        AChange.After]);
    TChangeKind.FileAdded:
      Result := TAtlasRebuildTexts.Fmt(TAtlasRebuildTextId.ReasonFileAdded, [mFile]);
    TChangeKind.FileRemoved:
      Result := TAtlasRebuildTexts.Fmt(TAtlasRebuildTextId.ReasonFileRemoved, [mFile]);
  else
    Result := TAtlasRebuildTexts.Fmt(TAtlasRebuildTextId.ReasonFileChanged, [mFile]);
  end;
end;

{ TAtlasRebuildAdvice }

function TAtlasRebuildAdvice.Signature: string;
begin
  Result := IntToStr(Ord(Scope)) + '|' + IntToStr(ChangeCount) + '|' + string.Join(',', Units);
  if Length(Changes) > 0 then
  begin
    Result := Result + '|' + Changes[0].Kind + '|' + Changes[0].Name + '|' + Changes[0].After;
  end;
end;

{ TAtlasRebuildAdvices }

class function TAtlasRebuildAdvices.Arguments(const AProject: TAtlasCompileProject; const ACompiler: string;
  AStore: Boolean): string;
var
  mMode: string;
begin
  mMode := 'check';
  if AStore then
  begin
    mMode := 'store';
  end;
  Result := '[{"project":' + TJsonText.Quote(AProject.FileName) + ',"config":' +
    TJsonText.Quote(AProject.Configuration) + ',"platform":' + TJsonText.Quote(AProject.Platform) +
    ',"compiler":' + TJsonText.Quote(ACompiler) + ',"mode":' + TJsonText.Quote(mMode) + '}]';
end;

class function TAtlasRebuildAdvices.ReadAdvice(const AAnswer: string; out AAdvice: TAtlasRebuildAdvice): Boolean;
var
  mRoot: TJSONObject;
  mItem: TJSONValue;
  mChange: TAtlasRebuildChange;
begin
  AAdvice := Default(TAtlasRebuildAdvice);
  mRoot := TJsonRead.ParseObject(AAnswer);
  try
    Result := (mRoot <> nil) and not TJsonRead.Flag(mRoot, 'pending') and TJsonRead.Flag(mRoot, 'known');
    if not Result then
    begin
      Exit;
    end;
    AAdvice.Scope := ScopeOf(TJsonRead.Text(mRoot, 'scope'));
    AAdvice.ChangeCount := TJsonRead.Int(mRoot, 'changeCount');
    mItem := TJsonRead.Value(mRoot, 'units');
    if mItem is TJSONArray then
    begin
      for mItem in TJSONArray(mItem) do
      begin
        AAdvice.Units := AAdvice.Units + [mItem.Value];
      end;
    end;
    mItem := TJsonRead.Value(mRoot, 'sourceUnits');
    AAdvice.HasSourceUnits := mItem is TJSONArray;
    if AAdvice.HasSourceUnits then
    begin
      for mItem in TJSONArray(mItem) do
      begin
        AAdvice.SourceUnits := AAdvice.SourceUnits + [mItem.Value];
      end;
    end;
    mItem := TJsonRead.Value(mRoot, 'changes');
    if mItem is TJSONArray then
    begin
      for mItem in TJSONArray(mItem) do
      begin
        if ReadChange(mItem, mChange) then
        begin
          AAdvice.Changes := AAdvice.Changes + [mChange];
        end;
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

class function TAtlasRebuildAdvices.Reason(const AAdvice: TAtlasRebuildAdvice): string;
var
  mTexts: TArray<string>;
  mIndex, mRest: Integer;
begin
  mTexts := nil;
  for mIndex := 0 to High(AAdvice.Changes) do
  begin
    if mIndex >= cMaxReasons then
    begin
      Break;
    end;
    mTexts := mTexts + [ChangeText(AAdvice.Changes[mIndex])];
  end;
  Result := string.Join('; ', mTexts);
  mRest := AAdvice.ChangeCount - Length(mTexts);
  if mRest > 0 then
  begin
    Result := Result + ' ' + TAtlasRebuildTexts.Fmt(TAtlasRebuildTextId.ReasonMore, [mRest]);
  end;
end;

class function TAtlasRebuildAdvices.Select(const ADcus: TArray<string>; const AAdvice: TAtlasRebuildAdvice):
  TArray<string>;
var
  mFile, mName: string;
  mWanted: TArray<string>;
  mNames: THashSet<string>;
begin
  Result := nil;
  if AAdvice.Scope = TAtlasRebuildScope.None then
  begin
    Exit;
  end;
  // P-05: sourceUnits umfasst den ganzen Uses-Graphen; ein Satz statt einer Schleife je .dcu.
  mWanted := AAdvice.Units;
  if AAdvice.Scope = TAtlasRebuildScope.All then
  begin
    // Nur .dcu mit Quelltext; ohne Liste (älterer Server) nichts.
    mWanted := AAdvice.SourceUnits;
  end;
  // Kleingeschrieben wie SameText (nur ASCII); FPC kennt THashSet.Create(Comparer) nicht.
  mNames := THashSet<string>.Create;
  try
    for mName in mWanted do
    begin
      mNames.Add(LowerCase(mName));
    end;
    for mFile in ADcus do
    begin
      if SameText(ExtractFileExt(mFile), cDcuExtension) and
        mNames.Contains(LowerCase(ChangeFileExt(ExtractFileName(mFile), ''))) then
      begin
        Result := Result + [mFile];
      end;
    end;
  finally
    mNames.Free;
  end;
end;

class function TAtlasRebuildAdvices.Question(const AAdvice: TAtlasRebuildAdvice; const ADcus: TArray<string>):
  string;
var
  mWhat, mFile, mFolder: string;
  mFolders: TArray<string>;
  mKnown: Boolean;
  mIndex: Integer;
begin
  if AAdvice.Scope = TAtlasRebuildScope.All then
  begin
    mWhat := TAtlasRebuildTexts.Text(TAtlasRebuildTextId.WhatAll);
  end
  else
  begin
    mWhat := TAtlasRebuildTexts.Fmt(TAtlasRebuildTextId.WhatUnits, [Length(AAdvice.Units)]);
  end;
  mFolders := nil;
  for mFile in ADcus do
  begin
    mFolder := ExtractFileDir(mFile.Replace('/', PathDelim));
    mKnown := False;
    for mIndex := 0 to High(mFolders) do
    begin
      mKnown := mKnown or TPathKeys.Same(mFolders[mIndex], mFolder);
    end;
    if not mKnown then
    begin
      mFolders := mFolders + [mFolder];
    end;
  end;
  Result := TAtlasRebuildTexts.Fmt(TAtlasRebuildTextId.Question, [Reason(AAdvice), mWhat, Length(ADcus),
    string.Join(', ', mFolders)]);
end;

end.
