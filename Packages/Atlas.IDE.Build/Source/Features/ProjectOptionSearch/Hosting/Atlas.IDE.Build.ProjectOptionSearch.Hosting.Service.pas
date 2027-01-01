/// <summary>„Optionen suchen …“ in der IDE: modaler Dialog mit Suche beim Server und Öffnen der Projektoptionen auf der
/// Seite des Treffers.</summary>
/// <remarks>
/// „Optionen suchen …“ (#792) in der IDE:
/// - Execute (Befehl der Palette und Eintrag im Untermenü „Build“): der modale Dialog
///   (Atlas.IDE.Build.ProjectOptionSearch.Hosting.Dialog) mit dem Suchfeld; jede Eingabe schickt
///   atlas.server.projectOptionSearch im Hintergrund an den Server. Eine ältere Antwort nach einer neueren Anfrage
///   fällt weg, ebenso jede Antwort nach dem Schließen.
/// - Enter schließt den Dialog, danach öffnet OpenHit die Projektoptionen der IDE auf der Seite des Treffers. Gelingt
///   die Seitenwahl nicht (sie ist inoffiziell, die IDE kennt sie nicht), nennt eine Meldung die Seite.
/// - Query und OpenHit nutzt auch die Befehlspalette („option: range“,
///   Atlas.IDE.Build.ProjectOptionSearch.Adapters.Palette), Query ohne Dialog.
/// - Dienste (Befehl im Hintergrund, Projekt, Seitenwahl, Zwischenablage, Meldungen) reicht die Shell als
///   TAtlasOptionSearchServices herein und gibt den Dienst beim Abmelden frei (Regel 3).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.ProjectOptionSearch.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Dialogs.Contract,
  Atlas.Plugin.Dialogs.Flow,
  Atlas.IDE.Build.ProjectOptionSearch.Contract;

type
  /// <summary>„Optionen suchen …“ als Dialog und für die Befehlspalette.</summary>
  IAtlasOptionSearchService = interface(IAtlasDialogFlow)
    ['{E5308FC2-6B1D-47A9-8D4F-1C9AE7B25063}']
    /// <summary>Dialog zeigen, mit AQuery im Suchfeld; wählt der Benutzer einen Treffer, öffnet die Seite.</summary>
    procedure Execute(const AQuery: string);
    /// <summary>Suche ohne Dialog (Befehlspalette): ADone bekommt das Ergebnis im Hauptthread; ein neuerer Aufruf
    /// macht den älteren wirkungslos. False, wenn der Server nicht erreichbar ist oder kein Projekt offen ist.
    /// </summary>
    function Query(const AQuery: string; const ADone: TProc<TAtlasOptionSearchResult>): Boolean;
    /// <summary>Projektoptionen auf der Seite des Treffers öffnen.</summary>
    procedure OpenHit(const AHit: TAtlasOptionSearchHit);
    /// <summary>Name und Werte des Treffers in die Zwischenablage.</summary>
    procedure CopyHit(const AHit: TAtlasOptionSearchHit; const AColumns: TArray<string>);
  end;

  /// <summary>Umsetzung mit den Diensten der Shell; gilt von Create bis Close.</summary>
  TAtlasOptionSearchService = class(TAtlasDialogFlow, IAtlasOptionSearchService)
  private
    FServices: TAtlasOptionSearchServices;
    /// <summary>Nummer der letzten Anfrage der Palette.</summary>
    FPaletteRequest: Integer;
    /// <summary>Der offene Dialog oder nil.</summary>
    FDialog: TObject;
    /// <summary>Gibt AText als Meldung aus.</summary>
    procedure Message(const AText: string);
    /// <summary>Schickt die Suche AQuery für das aktive Projekt an den Server; False, wenn es kein Projekt gibt oder
    /// ein Dienst fehlt.</summary>
    function Ask(const AQuery: string; const ADone: TProc<string>): Boolean;
    /// <summary>Sucht AQuery im offenen Dialog; die Antwort kommt über SearchArrived.</summary>
    procedure Search(const AQuery: string);
    /// <summary>Zeigt die Antwort im offenen Dialog.</summary>
    procedure SearchArrived(const AAnswer: string);
    /// <summary>Zeigt den modalen Dialog für AProject mit dem Suchtext AQuery und sucht gleich.</summary>
    procedure ShowDialog(const AProject, AQuery: string);
  protected
    /// <inheritdoc/>
    procedure Forget; override;
  public
    /// <summary>Dienst mit den Diensten AServices der Shell.</summary>
    constructor Create(const AServices: TAtlasOptionSearchServices);
    /// <inheritdoc/>
    procedure Execute(const AQuery: string);
    /// <inheritdoc/>
    function Query(const AQuery: string; const ADone: TProc<TAtlasOptionSearchResult>): Boolean;
    /// <inheritdoc/>
    procedure OpenHit(const AHit: TAtlasOptionSearchHit);
    /// <inheritdoc/>
    procedure CopyHit(const AHit: TAtlasOptionSearchHit; const AColumns: TArray<string>);
  end;

implementation

uses
  System.UITypes,
  Atlas.IDE.Build.ProjectOptionSearch.Hosting.Dialog,
  Atlas.IDE.Build.ProjectOptionSearch.Hosting.Texts;

const
  cCommand = 'atlas.server.projectOptionSearch';
  /// <summary>Der Server liest die Projektdatei von der Platte; das geht schnell. Die Grenze gilt nur einer
  /// hängenden Verbindung.</summary>
  cTimeoutMs = 15000;

{ TAtlasOptionSearchService }

constructor TAtlasOptionSearchService.Create(const AServices: TAtlasOptionSearchServices);
begin
  inherited Create;
  FServices := AServices;
end;

procedure TAtlasOptionSearchService.Forget;
begin
  FServices := Default(TAtlasOptionSearchServices);
  FDialog := nil;
end;

procedure TAtlasOptionSearchService.Message(const AText: string);
begin
  // Ohne Meldungsansicht (Abbau läuft: Close leert die Dienste) bleibt die Meldung still.
  if not Assigned(FServices.Message) then
  begin
    Exit;
  end;
  FServices.Message(AText);
end;

function TAtlasOptionSearchService.Ask(const AQuery: string; const ADone: TProc<string>): Boolean;
var
  mProject: string;
begin
  mProject := '';
  if Assigned(FServices.Project) then
  begin
    mProject := FServices.Project();
  end;
  Result := (mProject <> '') and Assigned(FServices.Run) and (FServices.Logic <> nil) and
    FServices.Run(cCommand, FServices.Logic.Arguments(mProject, AQuery), cTimeoutMs, ADone);
end;

procedure TAtlasOptionSearchService.Execute(const AQuery: string);
var
  mKeep: IInterface;
  mProject: string;
begin
  if not Ready then
  begin
    Exit;
  end;
  mProject := '';
  if Assigned(FServices.Project) then
  begin
    mProject := FServices.Project();
  end;
  if mProject = '' then
  begin
    Message(TAtlasOptionSearchStrings.Text(TAtlasOptionSearchTextId.NoProject));
    Exit;
  end;
  // Meldet sich das Modul ab, solange der Dialog offen ist, lebt das Objekt bis zum Ende dieser Methode.
  mKeep := Self;
  Busy := True;
  try
    ShowDialog(mProject, AQuery);
  finally
    Busy := False;
  end;
end;

procedure TAtlasOptionSearchService.ShowDialog(const AProject, AQuery: string);
var
  mDialog: TAtlasOptionSearchDialog;
  mHit: TAtlasOptionSearchHit;
  mChosen: Boolean;
  mClosed: TModalResult;
begin
  mDialog := TAtlasOptionSearchDialog.CreateDialog(nil, ChangeFileExt(ExtractFileName(AProject), ''), AQuery);
  try
    mDialog.OnSearch := Search;
    mDialog.OnCopy := CopyHit;
    FDialog := mDialog;
    try
      Search(AQuery);
      mClosed := mDialog.ShowModal;
    finally
      // Antworten, die später kommen, finden keinen Dialog mehr.
      FDialog := nil;
      DropRequests;
    end;
    mChosen := (mClosed = mrOk) and mDialog.SelectedHit(mHit);
  finally
    mDialog.Free;
  end;
  // Erst nach dem Schließen: Die Projektoptionen der IDE sind selbst modal.
  if mChosen then
  begin
    OpenHit(mHit);
  end;
end;

procedure TAtlasOptionSearchService.Search(const AQuery: string);
var
  mSelf: IAtlasDialogFlow;
  mRequest: Integer;
begin
  if FDialog = nil then
  begin
    Exit;
  end;
  mRequest := NewRequest;
  mSelf := Self;
  if not Ask(AQuery,
    procedure(AAnswer: string)
    begin
      if mSelf.IsCurrent(mRequest) then
      begin
        SearchArrived(AAnswer);
      end;
    end) then
  begin
    TAtlasOptionSearchDialog(FDialog).ShowError(TAtlasOptionSearchStrings.Text(TAtlasOptionSearchTextId.NoServer));
  end;
end;

procedure TAtlasOptionSearchService.SearchArrived(const AAnswer: string);
var
  mResult: TAtlasOptionSearchResult;
begin
  if FDialog = nil then
  begin
    Exit;
  end;
  if FServices.Logic.Read(AAnswer, mResult) then
  begin
    TAtlasOptionSearchDialog(FDialog).ShowResult(mResult);
  end
  else
  begin
    TAtlasOptionSearchDialog(FDialog).ShowError(TAtlasOptionSearchStrings.Text(TAtlasOptionSearchTextId.NoAnswer));
  end;
end;

function TAtlasOptionSearchService.Query(const AQuery: string;
  const ADone: TProc<TAtlasOptionSearchResult>): Boolean;
var
  mSelf: IAtlasDialogFlow;
  mRequest: Integer;
begin
  Inc(FPaletteRequest);
  mRequest := FPaletteRequest;
  mSelf := Self;
  Result := Ask(AQuery,
    procedure(AAnswer: string)
    var
      mResult: TAtlasOptionSearchResult;
    begin
      if not mSelf.Closed and (mRequest = FPaletteRequest) and FServices.Logic.Read(AAnswer, mResult) then
      begin
        ADone(mResult);
      end;
    end);
end;

procedure TAtlasOptionSearchService.OpenHit(const AHit: TAtlasOptionSearchHit);
var
  mProject: string;
begin
  if not Assigned(FServices.Project) or not Assigned(FServices.OpenPage) then
  begin
    Exit;
  end;
  mProject := FServices.Project();
  if mProject = '' then
  begin
    Message(TAtlasOptionSearchStrings.Text(TAtlasOptionSearchTextId.NoProject));
    Exit;
  end;
  if FServices.OpenPage(mProject, AHit.PageLeaves, AHit.PageGroups) then
  begin
    Exit;
  end;
  if AHit.HasPage then
  begin
    Message(TAtlasOptionSearchStrings.PageHint(AHit));
  end
  else
  begin
    Message(TAtlasOptionSearchStrings.Text(TAtlasOptionSearchTextId.NoPage));
  end;
end;

procedure TAtlasOptionSearchService.CopyHit(const AHit: TAtlasOptionSearchHit; const AColumns: TArray<string>);
begin
  if Assigned(FServices.Copy) then
  begin
    FServices.Copy(TAtlasOptionSearchStrings.CopyText(AHit, AColumns));
    Message(TAtlasOptionSearchStrings.Fmt(TAtlasOptionSearchTextId.Copied, [AHit.Display]));
  end;
end;

end.
