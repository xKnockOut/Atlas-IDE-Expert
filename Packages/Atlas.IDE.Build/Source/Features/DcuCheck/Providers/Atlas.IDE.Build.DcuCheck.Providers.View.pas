/// <summary>Kern der Prüfung auf veraltete und fremde .dcu-Dateien ohne VCL und Open Tools API: Argumente, Antwort und
/// Auslöser.</summary>
/// <remarks>
/// Prüfung auf veraltete, doppelte und fremde .dcu-Dateien (#552), Kern ohne VCL und Open Tools API:
/// TAtlasDcuCheckReader baut die Argumente von atlas.server.dcuCheck, liest die Antwort, erkennt die Fehler F2051,
/// F2063 und F2084 mit den Units, die sie nennen, und wählt die Dateien, die in den Papierkorb dürfen.</remarks>
unit Atlas.IDE.Build.DcuCheck.Providers.View;

interface

uses
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.DcuCheck.Contract;

type
  TAtlasDcuCheckReader = class(TInterfacedObject, IAtlasDcuCheckLogic)
  public
    /// <inheritdoc/>
    function Arguments(const AContext: TAtlasDcuContext; const AUnits: TArray<string>): string;
    /// <inheritdoc/>
    function Read(const AAnswer: string; out AResult: TAtlasDcuAnswer): Boolean;
    /// <inheritdoc/>
    function Trigger(const AMessages: TArray<TAtlasCompilerMessage>; out AUnits: TArray<string>): Boolean;
    /// <inheritdoc/>
    function RemovableFiles(const AFindings: TArray<TAtlasDcuFinding>): TArray<TAtlasDcuFile>;
    /// <summary>Die Unit, die eine Meldung F2051 („Unit X …“) oder F2063 („… 'X' …“) nennt; '' sonst.</summary>
    class function UnitOfMessage(const ACode, AText: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Text.PathKeys;

const
  cInstallRole = 'install';
  cCodeVersion = 'F2051';
  cCodeUsedUnit = 'F2063';
  cCodeInternal = 'F2084';
  cUnitWord = 'Unit ';
  cQuote = '''';
  cKindNames: array[TAtlasDcuKind] of string = ('duplicate', 'stale', 'foreign');

function KindOf(const AName: string): TAtlasDcuKind;
begin
  Result := TAtlasDcuKind.Duplicate;
  if AName = cKindNames[TAtlasDcuKind.Stale] then
  begin
    Result := TAtlasDcuKind.Stale;
  end;
  if AName = cKindNames[TAtlasDcuKind.Foreign] then
  begin
    Result := TAtlasDcuKind.Foreign;
  end;
end;

function ReadFile(AItem: TJSONObject): TAtlasDcuFile;
begin
  Result := Default(TAtlasDcuFile);
  Result.FileName := TJsonRead.Text(AItem, 'file');
  Result.Name := TJsonRead.Text(AItem, 'name');
  Result.Date := TJsonRead.Text(AItem, 'date');
  Result.Role := TJsonRead.Text(AItem, 'role');
  Result.Removable := TJsonRead.Flag(AItem, 'removable') and (Result.Role <> cInstallRole);
end;

function ReadFinding(AItem: TJSONObject): TAtlasDcuFinding;
var
  mFile: TJSONObject;
begin
  Result := Default(TAtlasDcuFinding);
  Result.Kind := KindOf(TJsonRead.Text(AItem, 'kind'));
  Result.UnitName := TJsonRead.Text(AItem, 'unit');
  for mFile in TJsonRead.Objects(AItem, 'files') do
  begin
    Result.Files := Result.Files + [ReadFile(mFile)];
  end;
  Result.Source := TJsonRead.Text(AItem, 'source');
  Result.SourceDate := TJsonRead.Text(AItem, 'sourceDate');
  Result.Header := TJsonRead.Text(AItem, 'header');
  Result.Reference := TJsonRead.Text(AItem, 'reference');
end;

{ TAtlasDcuCheckReader }

function TAtlasDcuCheckReader.Arguments(const AContext: TAtlasDcuContext; const AUnits: TArray<string>): string;
begin
  Result := '[{"outputFolder":' + TJsonText.Quote(AContext.OutputFolder) + ',"searchPaths":' +
    TJsonText.List(AContext.SearchFolders) + ',"libraryPaths":' + TJsonText.List(AContext.LibraryFolders) +
    ',"installFolder":' + TJsonText.Quote(AContext.InstallFolder) + ',"units":' + TJsonText.List(AUnits) + '}]';
end;

function TAtlasDcuCheckReader.Read(const AAnswer: string; out AResult: TAtlasDcuAnswer): Boolean;
var
  mRoot: TJSONObject;
  mItem: TJSONObject;
begin
  AResult := Default(TAtlasDcuAnswer);
  mRoot := TJsonRead.ParseObject(AAnswer);
  Result := mRoot <> nil;
  if Result then
  begin
    try
      Result := TJsonRead.Value(mRoot, 'findings') is TJSONArray;
      for mItem in TJsonRead.Objects(mRoot, 'findings') do
      begin
        AResult.Findings := AResult.Findings + [ReadFinding(mItem)];
      end;
      AResult.Folders := TJsonRead.Int(mRoot, 'folders');
      AResult.Files := TJsonRead.Int(mRoot, 'files');
      AResult.ForeignChecked := TJsonRead.Flag(mRoot, 'foreignChecked');
    finally
      mRoot.Free;
    end;
  end;
end;

class function TAtlasDcuCheckReader.UnitOfMessage(const ACode, AText: string): string;
var
  mStart, mStop: Integer;
begin
  Result := '';
  if SameText(ACode, cCodeVersion) then
  begin
    mStart := Pos(cUnitWord, AText);
    if mStart > 0 then
    begin
      mStart := mStart + Length(cUnitWord);
      mStop := mStart;
      while (mStop <= Length(AText)) and (AText[mStop] <> ' ') do
      begin
        Inc(mStop);
      end;
      Result := Copy(AText, mStart, mStop - mStart);
    end;
  end;
  if SameText(ACode, cCodeUsedUnit) then
  begin
    mStart := Pos(cQuote, AText);
    mStop := 0;
    if mStart > 0 then
    begin
      mStop := Pos(cQuote, Copy(AText, mStart + 1, Length(AText)));
    end;
    if mStop > 1 then
    begin
      Result := Copy(AText, mStart + 1, mStop - 1);
    end;
  end;
end;

function TAtlasDcuCheckReader.Trigger(const AMessages: TArray<TAtlasCompilerMessage>;
  out AUnits: TArray<string>): Boolean;
var
  mMessage: TAtlasCompilerMessage;
  mUnit, mKnown: string;
  mSeen: Boolean;
begin
  Result := False;
  AUnits := nil;
  for mMessage in AMessages do
  begin
    if SameText(mMessage.Code, cCodeInternal) then
    begin
      Result := True;
    end;
    mUnit := UnitOfMessage(mMessage.Code, mMessage.Text);
    if SameText(mMessage.Code, cCodeVersion) or SameText(mMessage.Code, cCodeUsedUnit) then
    begin
      Result := True;
    end;
    if mUnit <> '' then
    begin
      mSeen := False;
      for mKnown in AUnits do
      begin
        mSeen := mSeen or SameText(mKnown, mUnit);
      end;
      if not mSeen then
      begin
        AUnits := AUnits + [mUnit];
      end;
    end;
  end;
end;

function TAtlasDcuCheckReader.RemovableFiles(const AFindings: TArray<TAtlasDcuFinding>):
  TArray<TAtlasDcuFile>;
var
  mFinding: TAtlasDcuFinding;
  mFile, mKnown: TAtlasDcuFile;
  mSeen: Boolean;
begin
  Result := nil;
  for mFinding in AFindings do
  begin
    for mFile in mFinding.Files do
    begin
      if not mFile.Removable or (mFile.Role = cInstallRole) then
      begin
        Continue;
      end;
      mSeen := False;
      for mKnown in Result do
      begin
        mSeen := mSeen or TPathKeys.Same(mKnown.FileName, mFile.FileName);
      end;
      if not mSeen then
      begin
        Result := Result + [mFile];
      end;
    end;
  end;
end;

end.
