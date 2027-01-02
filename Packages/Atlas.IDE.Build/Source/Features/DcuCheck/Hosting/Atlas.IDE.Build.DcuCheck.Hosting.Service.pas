/// <summary>Prüfung auf veraltete, doppelte und fremde .dcu-Dateien: Befunde des Servers ins Meldungsfenster, auf
/// Befehl Aufräumen und Neubau.</summary>
/// <remarks>
/// Prüfung auf veraltete, doppelte und fremde .dcu-Dateien (#552): fragt den Server (atlas.server.dcuCheck) nach den
/// Dateien im Suchpfad des Projekts und schreibt jeden Befund mit Fundstellen und Datum als Zeile in die Gruppe Atlas
/// des Meldungsfensters. Auf Befehl (AInteractive) bietet sie an, die abholbaren .dcu in den Papierkorb zu verschieben
/// und neu zu bauen. Nach einem Compile mit F2051, F2063 oder F2084 (build.checkDcus) prüft sie von selbst, aber nur
/// mit Meldungen und dem Hinweis auf den Befehl. Argumente, Antwort und Auslöser stehen hinter IAtlasDcuCheckLogic, der
/// Papierkorb hinter IAtlasDcuRecycleBin. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.DcuCheck.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.DcuCheck.Contract;

type
  TAtlasDcuCheckService = class
  private
    FServices: TAtlasDcuServices;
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
  end;

implementation

uses
  Atlas.IDE.Build.DcuCheck.Hosting.Texts;

const
  cSeparator = '; ';
  cListed = 10;
  cDone = -1;

{ Hilfen }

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
  if not FServices.Logic.Read(AAnswer, mAnswer) then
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
  for mFile in FServices.Logic.RemovableFiles(mAnswer.Findings) do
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
    if FServices.RecycleBin.Recycle(mFile, AContext.InstallFolder) then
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
  if not FServices.Run(FServices.Logic.Arguments(mContext, AUnits),
    procedure(AAnswer: string)
    begin
      Answered(AInteractive, mContext, AAnswer, ADone);
    end) then
  begin
    if AInteractive then
    begin
      FServices.Message(TAtlasDcuTexts.Fmt(TAtlasDcuTextId.NoServer, [ExtractFileName(mContext.Project)]));
    end;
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
  if FServices.Logic.Trigger(AMessages, mUnits) then
  begin
    Check(False, AProject.FileName, mUnits, nil);
  end;
end;

end.
