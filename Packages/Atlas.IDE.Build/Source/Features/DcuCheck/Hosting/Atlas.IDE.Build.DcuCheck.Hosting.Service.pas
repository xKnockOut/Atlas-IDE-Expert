/// <summary>Prüfung auf veraltete, doppelte und fremde .dcu-Dateien: Befunde des Servers ins Meldungsfenster, auf
/// Befehl Aufräumen und Neubau.</summary>
/// <remarks>
/// Prüfung auf veraltete, doppelte und fremde .dcu-Dateien (#552): fragt den Server (atlas.server.dcuCheck) nach den
/// Dateien im Suchpfad des Projekts und schreibt jeden Befund mit Fundstellen und Datum als Zeile in die Gruppe Atlas
/// des Meldungsfensters. Auf Befehl (AInteractive) bietet sie an, die abholbaren .dcu in den Papierkorb zu verschieben
/// und neu zu bauen. Nach einem Compile mit F2051, F2063 oder F2084 (build.checkDcus) prüft sie von selbst, aber nur
/// mit Meldungen und dem Hinweis auf den Befehl. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.DcuCheck.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.DcuCheck.Contract;

type
  /// <summary>Antwort des Servers.</summary>
  TAtlasDcuAnswer = record
    Findings: TArray<TAtlasDcuFinding>;
    Folders: Integer;
    Files: Integer;
    ForeignChecked: Boolean;
  end;

  TAtlasDcuCheckService = class
  private
    FServices: TAtlasDcuServices;
    /// <summary>Argumente von atlas.server.dcuCheck: Ausgabeordner, Such- und Bibliothekspfade, Installationsordner und
    /// die Units AUnits.</summary>
    class function Arguments(const AContext: TAtlasDcuContext; const AUnits: TArray<string>): string; static;
    /// <summary>Schreibt den Befund AFinding als Meldung (doppelt, veraltet, fremd).</summary>
    procedure Report(const AFinding: TAtlasDcuFinding);
    /// <summary>Wertet die Antwort aus: Befunde melden und auf Befehl (AInteractive) das Aufräumen anbieten.</summary>
    procedure Answered(AInteractive: Boolean; const AContext: TAtlasDcuContext; const AAnswer: string;
      const ADone: TProc<Integer>);
    /// <summary>Fragt, ob die Dateien AFiles in den Papierkorb sollen, und räumt danach auf.</summary>
    procedure Offer(const AContext: TAtlasDcuContext; const AFiles: TArray<string>);
    /// <summary>Verschiebt die Dateien AFiles in den Papierkorb, meldet die Zahl und baut neu.</summary>
    procedure Remove(const AContext: TAtlasDcuContext; const AFiles: TArray<string>);
  public
    /// <summary>Merkt die Dienste der IDE.</summary>
    constructor Create(const AServices: TAtlasDcuServices);
    /// <summary>Prüft AProjectFile ('' = das aktive Projekt), nur die Units AUnits (leer = alle); ADone (optional)
    /// bekommt die Zahl der Befunde, -1 ohne Projekt, ohne Server oder bei unlesbarer Antwort. Der Aufrufer hält das
    /// Objekt bis dahin.</summary>
    procedure Check(AInteractive: Boolean; const AProjectFile: string; const AUnits: TArray<string>;
      const ADone: TProc<Integer>); overload;
    /// <summary>Wie oben für das aktive Projekt und alle Units, ohne Rückmeldung der Zahl.</summary>
    procedure Check(AInteractive: Boolean); overload;
    /// <summary>Hört auf das Ende eines Compilerlaufs: nach einem Fehler mit F2051, F2063 oder F2084 prüft sie das
    /// Projekt (nur Meldungen), wenn build.checkDcus an ist. Hintergrundprüfungen zählen nicht.</summary>
    procedure CompileFinished(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded: Boolean);
    /// <summary>Liest die Antwort des Servers; False, wenn sie keine Antwort der Prüfung ist.</summary>
    class function ReadAnswer(const AAnswer: string; out AResult: TAtlasDcuAnswer): Boolean; static;
    /// <summary>Ist unter AMessages einer der Fehler F2051, F2063 oder F2084? AUnits sind die Units, die F2051 und
    /// F2063 nennen (ohne Doppelte); leer, wenn keine genannt ist (dann gilt das ganze Projekt).</summary>
    class function Trigger(const AMessages: TArray<TAtlasCompilerMessage>; out AUnits: TArray<string>): Boolean;
      static;
    /// <summary>Die Unit, die eine Meldung F2051 („Unit X …“) oder F2063 („… 'X' …“) nennt; '' sonst.</summary>
    class function UnitOfMessage(const ACode, AText: string): string; static;
    /// <summary>Alle abholbaren .dcu der Befunde (ohne Doppelte), nie eine unter dem Installationsordner.</summary>
    class function RemovableFiles(const AFindings: TArray<TAtlasDcuFinding>): TArray<TAtlasDcuFile>; static;
  end;

implementation

uses
  System.JSON,
  Atlas.Text.Json,
  Atlas.Text.PathKeys,
  Atlas.IDE.Build.DcuCheck.Hosting.Texts;

const
  cSeparator = '; ';
  cInstallRole = 'install';
  cListed = 10;
  cDone = -1;
  cCodeVersion = 'F2051';
  cCodeUsedUnit = 'F2063';
  cCodeInternal = 'F2084';
  cUnitWord = 'Unit ';
  cQuote = '''';
  cKindNames: array[TAtlasDcuKind] of string = ('duplicate', 'stale', 'foreign');

{ Hilfen }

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

procedure Finish(const ADone: TProc<Integer>; ACount: Integer);
begin
  if not Assigned(ADone) then
  begin
    Exit;
  end;
  ADone(ACount);
end;

function FilesText(const AFiles: TArray<TAtlasDcuFile>): string;
var
  mFile: TAtlasDcuFile;
begin
  Result := '';
  for mFile in AFiles do
  begin
    if Result <> '' then
    begin
      Result := Result + cSeparator;
    end;
    Result := Result + mFile.FileName + ' (' + mFile.Date + ')';
  end;
end;

{ TAtlasDcuCheckService }

constructor TAtlasDcuCheckService.Create(const AServices: TAtlasDcuServices);
begin
  inherited Create;
  FServices := AServices;
end;

class function TAtlasDcuCheckService.ReadAnswer(const AAnswer: string; out AResult: TAtlasDcuAnswer): Boolean;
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

class function TAtlasDcuCheckService.UnitOfMessage(const ACode, AText: string): string;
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

class function TAtlasDcuCheckService.Trigger(const AMessages: TArray<TAtlasCompilerMessage>;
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

class function TAtlasDcuCheckService.RemovableFiles(const AFindings: TArray<TAtlasDcuFinding>):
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

class function TAtlasDcuCheckService.Arguments(const AContext: TAtlasDcuContext; const AUnits: TArray<string>): string;
begin
  Result := '[{"outputFolder":' + TJsonText.Quote(AContext.OutputFolder) + ',"searchPaths":' +
    TJsonText.List(AContext.SearchFolders) + ',"libraryPaths":' + TJsonText.List(AContext.LibraryFolders) +
    ',"installFolder":' + TJsonText.Quote(AContext.InstallFolder) + ',"units":' + TJsonText.List(AUnits) + '}]';
end;

procedure TAtlasDcuCheckService.Report(const AFinding: TAtlasDcuFinding);
begin
  case AFinding.Kind of
    TAtlasDcuKind.Duplicate:
      FServices.Message(TAtlasDcuTexts.Fmt(TAtlasDcuTextId.Duplicate, [AFinding.UnitName, Length(AFinding.Files),
        FilesText(AFinding.Files)]));
    TAtlasDcuKind.Stale:
      FServices.Message(TAtlasDcuTexts.Fmt(TAtlasDcuTextId.Stale, [AFinding.UnitName, AFinding.Files[0].FileName,
        AFinding.Files[0].Date, AFinding.Source, AFinding.SourceDate]));
    TAtlasDcuKind.Foreign:
      FServices.Message(TAtlasDcuTexts.Fmt(TAtlasDcuTextId.Foreign, [AFinding.UnitName, AFinding.Files[0].FileName,
        AFinding.Files[0].Date, AFinding.Header, AFinding.Reference]));
  end;
end;

procedure TAtlasDcuCheckService.Answered(AInteractive: Boolean; const AContext: TAtlasDcuContext;
  const AAnswer: string; const ADone: TProc<Integer>);
var
  mAnswer: TAtlasDcuAnswer;
  mFinding: TAtlasDcuFinding;
  mFiles: TArray<string>;
  mFile: TAtlasDcuFile;
  mName: string;
  mCleanId: TAtlasDcuTextId;
begin
  mName := ExtractFileName(AContext.Project);
  if not ReadAnswer(AAnswer, mAnswer) then
  begin
    FServices.Message(TAtlasDcuTexts.Fmt(TAtlasDcuTextId.Unreadable, [mName]));
    Finish(ADone, cDone);
    Exit;
  end;
  for mFinding in mAnswer.Findings do
  begin
    Report(mFinding);
  end;
  if AInteractive and (Length(mAnswer.Findings) = 0) then
  begin
    mCleanId := TAtlasDcuTextId.Clean;
    if not mAnswer.ForeignChecked then
    begin
      mCleanId := TAtlasDcuTextId.CleanNoHeader;
    end;
    FServices.Message(TAtlasDcuTexts.Fmt(mCleanId, [mName, mAnswer.Files, mAnswer.Folders]));
  end;
  mFiles := nil;
  for mFile in RemovableFiles(mAnswer.Findings) do
  begin
    mFiles := mFiles + [mFile.FileName];
  end;
  if Length(mFiles) > 0 then
  begin
    if AInteractive then
    begin
      FServices.Defer(
        procedure
        begin
          Offer(AContext, mFiles);
        end);
    end
    else
    begin
      FServices.Message(TAtlasDcuTexts.Text(TAtlasDcuTextId.Hint));
    end;
  end;
  Finish(ADone, Length(mAnswer.Findings));
end;

procedure TAtlasDcuCheckService.Offer(const AContext: TAtlasDcuContext; const AFiles: TArray<string>);
var
  mList: string;
begin
  mList := '';
  if Length(AFiles) > 0 then
  begin
    mList := string.Join(#13#10, Copy(AFiles, 0, cListed)) + #13#10;
  end;
  if Length(AFiles) > cListed then
  begin
    mList := mList + TAtlasDcuTexts.Fmt(TAtlasDcuTextId.AskMore, [Length(AFiles) - cListed]);
  end;
  if FServices.Confirm(TAtlasDcuTexts.Fmt(TAtlasDcuTextId.AskRemove, [Length(AFiles), mList])) then
  begin
    Remove(AContext, AFiles);
  end;
end;

procedure TAtlasDcuCheckService.Remove(const AContext: TAtlasDcuContext; const AFiles: TArray<string>);
var
  mFile, mReason: string;
  mMoved: Integer;
begin
  mMoved := 0;
  for mFile in AFiles do
  begin
    if FServices.Recycle(mFile) then
    begin
      Inc(mMoved);
    end
    else
    begin
      FServices.Message(TAtlasDcuTexts.Fmt(TAtlasDcuTextId.NotRemoved, [mFile]));
    end;
  end;
  if mMoved = 0 then
  begin
    Exit;
  end;
  FServices.Message(TAtlasDcuTexts.Fmt(TAtlasDcuTextId.Removed, [mMoved]));
  mReason := '';
  if FServices.Rebuild(AContext, mReason) then
  begin
    FServices.Message(TAtlasDcuTexts.Fmt(TAtlasDcuTextId.Rebuilding, [ExtractFileName(AContext.Project)]));
  end
  else
  begin
    FServices.Message(TAtlasDcuTexts.Fmt(TAtlasDcuTextId.RebuildFailed, [ExtractFileName(AContext.Project),
      mReason]));
  end;
end;

procedure TAtlasDcuCheckService.Check(AInteractive: Boolean);
begin
  Check(AInteractive, '', nil, nil);
end;

procedure TAtlasDcuCheckService.Check(AInteractive: Boolean; const AProjectFile: string;
  const AUnits: TArray<string>; const ADone: TProc<Integer>);
var
  mContext: TAtlasDcuContext;
begin
  mContext := FServices.Context(AProjectFile);
  if mContext.Project = '' then
  begin
    if AInteractive then
    begin
      FServices.Message(TAtlasDcuTexts.Text(TAtlasDcuTextId.NoProject));
    end;
    Finish(ADone, cDone);
    Exit;
  end;
  if not FServices.Run(Arguments(mContext, AUnits),
    procedure(AAnswer: string)
    begin
      Answered(AInteractive, mContext, AAnswer, ADone);
    end) then
  begin
    Finish(ADone, cDone);
  end;
end;

procedure TAtlasDcuCheckService.CompileFinished(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject; ASucceeded: Boolean);
var
  mUnits: TArray<string>;
begin
  if ASucceeded or AProject.Background or not FServices.Enabled() then
  begin
    Exit;
  end;
  if Trigger(AMessages, mUnits) then
  begin
    Check(False, AProject.FileName, mUnits, nil);
  end;
end;

end.
