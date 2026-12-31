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
///   TAtlasOptionSearchServices herein und nimmt sie beim Abmelden zurück (Regel 3).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.ProjectOptionSearch.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.ProjectOptionSearch.Contract;

type
  TAtlasIdeOptionSearch = class
  private class var
    FServices: TAtlasOptionSearchServices;
    FInstalled: Boolean;
    /// <summary>Nummer der letzten Anfrage des Dialogs; ältere Antworten fallen weg.</summary>
    FRequest: Integer;
    /// <summary>Nummer der letzten Anfrage der Palette.</summary>
    FPaletteRequest: Integer;
    /// <summary>Ein Aufruf vom Öffnen bis zum Schließen; ein zweiter solange tut nichts.</summary>
    FBusy: Boolean;
    /// <summary>Der offene Dialog oder nil.</summary>
    FDialog: TObject;
  private
    /// <summary>Gibt AText als Meldung aus.</summary>
    class procedure Message(const AText: string); static;
    /// <summary>Schickt die Suche AQuery für das aktive Projekt an den Server; False, wenn es kein Projekt gibt oder
    /// ein Dienst fehlt.</summary>
    class function Ask(const AQuery: string; const ADone: TProc<string>): Boolean; static;
    /// <summary>Sucht AQuery im offenen Dialog; die Antwort kommt über SearchArrived.</summary>
    class procedure Search(const AQuery: string); static;
    /// <summary>Zeigt die Antwort zur Anfrage ARequest im Dialog, wenn sie noch gilt.</summary>
    class procedure SearchArrived(ARequest: Integer; const AAnswer: string); static;
    /// <summary>Zeigt den modalen Dialog für AProject mit dem Suchtext AQuery und sucht gleich.</summary>
    class procedure ShowDialog(const AProject, AQuery: string); static;
  public
    /// <summary>Übernimmt die Dienste AServices.</summary>
    class procedure Install(const AServices: TAtlasOptionSearchServices); static;
    /// <summary>Vergisst die Dienste und den Dialog; offene Antworten bleiben wirkungslos.</summary>
    class procedure Uninstall; static;
    /// <summary>Dialog zeigen, mit AQuery im Suchfeld; wählt der Benutzer einen Treffer, öffnet die Seite.</summary>
    class procedure Execute(const AQuery: string); static;
    /// <summary>Suche ohne Dialog (Befehlspalette): ADone bekommt das Ergebnis im Hauptthread; ein neuerer Aufruf
    /// macht den älteren wirkungslos. False, wenn der Server nicht erreichbar ist oder kein Projekt offen ist.
    /// </summary>
    class function Query(const AQuery: string; const ADone: TProc<TAtlasOptionSearchResult>): Boolean; static;
    /// <summary>Projektoptionen auf der Seite des Treffers öffnen.</summary>
    class procedure OpenHit(const AHit: TAtlasOptionSearchHit); static;
    /// <summary>Name und Werte des Treffers in die Zwischenablage.</summary>
    class procedure CopyHit(const AHit: TAtlasOptionSearchHit; const AColumns: TArray<string>); static;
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

{ TAtlasIdeOptionSearch }

class procedure TAtlasIdeOptionSearch.Install(const AServices: TAtlasOptionSearchServices);
begin
  FServices := AServices;
  FInstalled := True;
  FBusy := False;
end;

class procedure TAtlasIdeOptionSearch.Uninstall;
begin
  FInstalled := False;
  FServices := Default(TAtlasOptionSearchServices);
  // Spätere Antworten gehören keinem Aufruf mehr.
  Inc(FRequest);
  Inc(FPaletteRequest);
  FDialog := nil;
  FBusy := False;
end;

class procedure TAtlasIdeOptionSearch.Message(const AText: string);
begin
  // Ohne Meldungsansicht (Abbau läuft: Uninstall leert die Dienste) bleibt die Meldung still.
  if not Assigned(FServices.Message) then
  begin
    Exit;
  end;
  FServices.Message(AText);
end;

class function TAtlasIdeOptionSearch.Ask(const AQuery: string; const ADone: TProc<string>): Boolean;
var
  mProject: string;
begin
  mProject := '';
  if Assigned(FServices.Project) then
  begin
    mProject := FServices.Project();
  end;
  Result := FInstalled and (mProject <> '') and Assigned(FServices.Run) and Assigned(FServices.Logic.Arguments) and
    Assigned(FServices.Logic.Read) and
    FServices.Run(cCommand, FServices.Logic.Arguments(mProject, AQuery), cTimeoutMs, ADone);
end;

class procedure TAtlasIdeOptionSearch.Execute(const AQuery: string);
var
  mProject: string;
begin
  if not FInstalled or FBusy then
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
  FBusy := True;
  try
    ShowDialog(mProject, AQuery);
  finally
    FBusy := False;
  end;
end;

class procedure TAtlasIdeOptionSearch.ShowDialog(const AProject, AQuery: string);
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
      Inc(FRequest);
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

class procedure TAtlasIdeOptionSearch.Search(const AQuery: string);
var
  mRequest: Integer;
begin
  if not FInstalled or (FDialog = nil) then
  begin
    Exit;
  end;
  Inc(FRequest);
  mRequest := FRequest;
  if not Ask(AQuery,
    procedure(AAnswer: string)
    begin
      SearchArrived(mRequest, AAnswer);
    end) then
  begin
    TAtlasOptionSearchDialog(FDialog).ShowError(TAtlasOptionSearchStrings.Text(TAtlasOptionSearchTextId.NoServer));
  end;
end;

class procedure TAtlasIdeOptionSearch.SearchArrived(ARequest: Integer; const AAnswer: string);
var
  mResult: TAtlasOptionSearchResult;
begin
  if not FInstalled or (FDialog = nil) or (ARequest <> FRequest) then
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

class function TAtlasIdeOptionSearch.Query(const AQuery: string;
  const ADone: TProc<TAtlasOptionSearchResult>): Boolean;
var
  mRequest: Integer;
begin
  Inc(FPaletteRequest);
  mRequest := FPaletteRequest;
  Result := Ask(AQuery,
    procedure(AAnswer: string)
    var
      mResult: TAtlasOptionSearchResult;
    begin
      if FInstalled and (mRequest = FPaletteRequest) and FServices.Logic.Read(AAnswer, mResult) then
      begin
        ADone(mResult);
      end;
    end);
end;

class procedure TAtlasIdeOptionSearch.OpenHit(const AHit: TAtlasOptionSearchHit);
var
  mProject: string;
begin
  if not FInstalled or not Assigned(FServices.Project) or not Assigned(FServices.OpenPage) then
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

class procedure TAtlasIdeOptionSearch.CopyHit(const AHit: TAtlasOptionSearchHit; const AColumns: TArray<string>);
begin
  if FInstalled and Assigned(FServices.Copy) then
  begin
    FServices.Copy(TAtlasOptionSearchStrings.CopyText(AHit, AColumns));
    Message(TAtlasOptionSearchStrings.Fmt(TAtlasOptionSearchTextId.Copied, [AHit.Display]));
  end;
end;

end.
