/// <summary>Code-Rundgänge, Ablauf ohne VCL: aufnehmen, Stellen hinzufügen, abspielen mit Leiste und löschen.</summary>
/// <remarks>
/// Code-Rundgänge (#2551), Ablauf ohne VCL: „Rundgang aufnehmen…“ fragt den
/// Namen und merkt den Rundgang (ein vorhandener gleichen Namens wird
/// fortgesetzt); „Stelle zum Rundgang hinzufügen…“ hängt die Zeile der
/// Schreibmarke mit einem Erklärtext an und speichert sofort (ohne laufende
/// Aufnahme beginnt sie eine). „Rundgang abspielen…“ wählt einen Rundgang des
/// Projekts und springt zum ersten Schritt; jeder Schritt öffnet die Datei (auch
/// eine geschlossene), sucht die Stelle im aktuellen Text wieder und zeigt in
/// der Leiste Name, „Schritt n von m“ und den Erklärtext. Die Leiste kann
/// zurück, weiter, den Schritt eine Stelle früher stellen, seinen Text ändern
/// und ihn entfernen; Esc oder ✕ beenden. Nicht gefundene Schritte springen an
/// die letzte bekannte Zeile und sagen es in der Leiste. „Rundgang löschen…“
/// entfernt die Datei nach Rückfrage. Abschaltbar über bookmarks.tours (prüfen
/// Befehle selbst). Dienste von Base (TAtlasMarksBase, darin das Projekt einer
/// Datei) und IDE (IAtlasMarksIde) setzt die Shell beim Start. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Bookmarks.Marks.TourService;

interface

uses
  System.SysUtils,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Tours;

type
  TAtlasIdeTours = class
  public
    /// <summary>Startet die Rundgänge mit den Diensten ABase und AIde.</summary>
    class procedure Start(const ABase: TAtlasMarksBase; const AIde: IAtlasMarksIde); static;
    /// <summary>Abmelden: Leiste schließen, Zustand und Dienste vergessen (Regel 3).</summary>
    class procedure Release; static;
    /// <summary>True zwischen Start und Stop.</summary>
    class function Running: Boolean; static;
    /// <summary>„Rundgang aufnehmen…“: fragt den Namen und beginnt die Aufnahme bzw. setzt einen gleichnamigen
    /// fort.</summary>
    class procedure RecordTour; static;
    /// <summary>„Stelle zum Rundgang hinzufügen…“: hängt die Zeile der Schreibmarke mit Erklärtext an und
    /// speichert.</summary>
    class procedure AddStep; static;
    /// <summary>„Rundgang abspielen…“: wählt einen Rundgang des Projekts und springt zum ersten Schritt.</summary>
    class procedure PlayTour; static;
    /// <summary>„Rundgang löschen…“: wählt einen Rundgang des Projekts und löscht ihn nach Rückfrage.</summary>
    class procedure DeleteTour; static;
    /// <summary>Knopf der Leiste bzw. Esc.</summary>
    class procedure Press(AButton: TAtlasTourButton); static;
    /// <summary>Gezeigter Rundgang (Count = 0 ohne) und sein Schritt (-1 ohne).</summary>
    class function Playing(out ATour: TAtlasTour): Integer; static;
    /// <summary>Stand der Leiste zum Schritt AStep von ATour.</summary>
    class function BarView(const ATour: TAtlasTour; AStep: Integer): TAtlasTourBarView; static;
  end;

implementation

uses
  System.DateUtils,
  Atlas.Text.PathKeys,
  Atlas.IDE.Bookmarks.Marks.Store,
  Atlas.IDE.Bookmarks.Marks.Texts;

type
  TState = record
    Base: TAtlasMarksBase;
    Ide: IAtlasMarksIde;
    Running: Boolean;
    /// <summary>Rundgang, an den „Stelle hinzufügen“ anhängt; FileName = '' ohne.</summary>
    Recording: TAtlasTour;
    Playing: TAtlasTour;
    Step: Integer;
  end;

var
  GState: TState;

procedure Say(const AText: string);
begin
  if Assigned(GState.Base.Message) then
  begin
    GState.Base.Message(AText);
  end;
end;

function TextOf(const AFileName: string): string;
begin
  Result := '';
  if Assigned(GState.Base.CurrentText) then
  begin
    Result := GState.Base.CurrentText(AFileName);
  end;
end;

function NowUtc: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

function ProjectOf(const AFileName: string): string;
begin
  Result := '';
  if Assigned(GState.Base.ProjectOf) then
  begin
    Result := GState.Base.ProjectOf(AFileName);
  end;
end;

/// <summary>Datei und Zeile der Schreibmarke; sonst Meldung und False.</summary>
function ActivePlace(out AFileName: string; out ALine: Integer): Boolean;
begin
  Result := GState.Running and (GState.Ide <> nil) and GState.Ide.ActiveFile(AFileName, ALine) and
    (AFileName <> '');
  if not Result and GState.Running then
  begin
    Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.TourNoEditor));
  end;
end;

function SaveTour(const ATour: TAtlasTour): Boolean;
begin
  Result := TAtlasTours.Save(ATour);
  if not Result then
  begin
    Say(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.TourSaveFailed, [ATour.Name]));
  end;
end;

procedure HideBar;
begin
  GState.Playing := Default(TAtlasTour);
  GState.Step := -1;
  if GState.Ide <> nil then
  begin
    GState.Ide.HideTourBar;
  end;
end;

procedure ButtonPressed(AButton: TAtlasTourButton);
begin
  TAtlasIdeTours.Press(AButton);
end;

/// <summary>Schritt GState.Step zeigen: Stelle wiederfinden, hinspringen, Leiste auffrischen.</summary>
procedure ShowStep;
var
  mMark: TAtlasBookmark;
  mText: string;
begin
  GState.Step := TAtlasTours.Clamp(GState.Step, GState.Playing.Count);
  if GState.Step < 0 then
  begin
    Say(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.TourEmpty, [GState.Playing.Name]));
    HideBar;
    Exit;
  end;
  mMark := GState.Playing.Steps.Bookmarks[GState.Step];
  mText := TextOf(mMark.FileName);
  // Erst wiederfinden (auch für den Hinweis „nicht gefunden“); geänderte Zeilen bleiben bis zum nächsten Speichern
  // im Speicher.
  if mText <> '' then
  begin
    GState.Playing.Steps.Relocate(mMark.FileName, mText);
    mMark := GState.Playing.Steps.Bookmarks[GState.Step];
  end;
  if Assigned(GState.Base.Open) and ((mText <> '') or FileExists(mMark.FileName)) then
  begin
    GState.Base.Open(mMark.FileName, mMark.Line);
  end;
  GState.Ide.ShowTourBar(TAtlasIdeTours.BarView(GState.Playing, GState.Step), ButtonPressed);
end;

/// <summary>Gleiche Datei wie der aufgenommene Rundgang: Änderungen der Leiste auch dort.</summary>
procedure SyncRecording;
begin
  if TPathKeys.Same(GState.Recording.FileName, GState.Playing.FileName) then
  begin
    GState.Recording := GState.Playing;
  end;
end;

{ TAtlasIdeTours }

class procedure TAtlasIdeTours.Start(const ABase: TAtlasMarksBase; const AIde: IAtlasMarksIde);
begin
  GState := Default(TState);
  GState.Base := ABase;
  GState.Ide := AIde;
  GState.Step := -1;
  GState.Running := True;
end;

class procedure TAtlasIdeTours.Release;
begin
  if GState.Running then
  begin
    HideBar;
  end;
  GState := Default(TState);
  GState.Step := -1;
end;

class function TAtlasIdeTours.Running: Boolean;
begin
  Result := GState.Running;
end;

class procedure TAtlasIdeTours.RecordTour;
var
  mFileName, mName, mProject: string;
  mLine: Integer;
begin
  if not ActivePlace(mFileName, mLine) then
  begin
    Exit;
  end;
  mName := GState.Recording.Name;
  if not GState.Ide.AskText(TAtlasMarksTexts.Text(TAtlasMarksTextId.TourAskName), mName) or
    (TAtlasTours.SafeName(mName) = '') then
  begin
    Exit;
  end;
  mProject := ProjectOf(mFileName);
  if TAtlasTours.FileFor(mProject, mName) = '' then
  begin
    Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.TourNoProject));
    Exit;
  end;
  // Gibt es den Rundgang schon, geht die Aufnahme dort weiter; fehlt die Datei, beginnt ein leerer. Eine neuere oder
  // gesperrte Datei bleibt unangetastet (Speichern meldet es).
  TAtlasTours.LoadTour(mProject, TAtlasTours.FileFor(mProject, mName), GState.Recording);
  Say(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.TourRecording, [GState.Recording.Name]));
end;

class procedure TAtlasIdeTours.AddStep;
var
  mFileName, mText, mStep: string;
  mLine: Integer;
begin
  if not ActivePlace(mFileName, mLine) then
  begin
    Exit;
  end;
  if GState.Recording.FileName = '' then
  begin
    RecordTour;
    if GState.Recording.FileName = '' then
    begin
      Exit;
    end;
  end;
  mStep := '';
  if not GState.Ide.AskText(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.TourAskStep, [GState.Recording.Count + 1,
    GState.Recording.Name, ExtractFileName(mFileName), mLine + 1]), mStep) or (Trim(mStep) = '') then
  begin
    Exit;
  end;
  mText := TextOf(mFileName);
  GState.Recording.Steps.Add(mFileName, mText, mLine, mStep, NowUtc);
  if SaveTour(GState.Recording) then
  begin
    Say(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.TourStepAdded, [GState.Recording.Count, GState.Recording.Name]));
  end;
  // Läuft derselbe Rundgang, kennt die Leiste den neuen Schritt.
  if TPathKeys.Same(GState.Recording.FileName, GState.Playing.FileName) then
  begin
    GState.Playing := GState.Recording;
    GState.Ide.ShowTourBar(BarView(GState.Playing, GState.Step), ButtonPressed);
  end;
end;

/// <summary>Palette über die Rundgänge von AProject; AOpen bekommt den Index.</summary>
procedure PickTour(const ATours: TArray<TAtlasTour>; const AOpen: TProc<string>);
var
  mPicks: TArray<TAtlasBookmarkPick>;
  mPick: TAtlasBookmarkPick;
  mIndex: Integer;
begin
  mPicks := nil;
  for mIndex := 0 to High(ATours) do
  begin
    mPick := Default(TAtlasBookmarkPick);
    mPick.Id := IntToStr(mIndex);
    mPick.Caption := ATours[mIndex].Name;
    mPick.Path := TAtlasMarksTexts.Fmt(TAtlasMarksTextId.TourSteps, [ATours[mIndex].Count]);
    if ATours[mIndex].Count > 0 then
    begin
      mPick.Description := ATours[mIndex].Steps.Bookmarks[0].Name;
    end;
    mPicks := mPicks + [mPick];
  end;
  GState.Ide.ShowPalette(mPicks, AOpen);
end;

/// <summary>Rundgänge des Projekts der Schreibmarke (sonst des aktiven); ohne: Meldung.</summary>
function ProjectTours(out ATours: TArray<TAtlasTour>): Boolean;
var
  mFileName, mProject: string;
  mLine: Integer;
begin
  ATours := nil;
  mProject := '';
  if (GState.Ide <> nil) and GState.Ide.ActiveFile(mFileName, mLine) then
  begin
    mProject := ProjectOf(mFileName);
  end;
  if mProject = '' then
  begin
    mProject := ProjectOf('');
  end;
  if mProject = '' then
  begin
    Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.TourNoProject));
    Exit(False);
  end;
  ATours := TAtlasTours.Load(mProject);
  Result := Length(ATours) > 0;
  if not Result then
  begin
    Say(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.TourNone, [ExtractFileName(mProject)]));
  end;
end;

class procedure TAtlasIdeTours.PlayTour;
var
  mTours: TArray<TAtlasTour>;
begin
  if not GState.Running or (GState.Ide = nil) or not ProjectTours(mTours) then
  begin
    Exit;
  end;
  PickTour(mTours,
    procedure(AId: string)
    var
      mIndex: Integer;
    begin
      mIndex := StrToIntDef(AId, -1);
      if not GState.Running or (mIndex < 0) or (mIndex > High(mTours)) then
      begin
        Exit;
      end;
      GState.Playing := mTours[mIndex];
      GState.Step := 0;
      ShowStep;
    end);
end;

class procedure TAtlasIdeTours.DeleteTour;
var
  mTours: TArray<TAtlasTour>;
begin
  if not GState.Running or (GState.Ide = nil) or not ProjectTours(mTours) then
  begin
    Exit;
  end;
  PickTour(mTours,
    procedure(AId: string)
    var
      mIndex: Integer;
    begin
      mIndex := StrToIntDef(AId, -1);
      if not GState.Running or (mIndex < 0) or (mIndex > High(mTours)) or
        not GState.Ide.Confirm(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.TourDeleteConfirm, [mTours[mIndex].Name])) then
      begin
        Exit;
      end;
      TAtlasTours.Delete(mTours[mIndex]);
      if TPathKeys.Same(GState.Playing.FileName, mTours[mIndex].FileName) then
      begin
        HideBar;
      end;
      if TPathKeys.Same(GState.Recording.FileName, mTours[mIndex].FileName) then
      begin
        GState.Recording := Default(TAtlasTour);
      end;
    end);
end;

procedure EditStep;
var
  mText: string;
begin
  mText := GState.Playing.Steps.Bookmarks[GState.Step].Name;
  if GState.Ide.AskText(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.TourAskEdit, [GState.Step + 1]), mText) and
    GState.Playing.Steps.Rename(GState.Playing.Steps.Bookmarks[GState.Step].Id, mText) then
  begin
    SaveTour(GState.Playing);
  end;
end;

procedure RemoveStep;
begin
  GState.Playing.Steps.Remove(GState.Playing.Steps.Bookmarks[GState.Step].Id);
  SaveTour(GState.Playing);
end;

procedure MoveEarlier;
var
  mSteps: TArray<TAtlasBookmark>;
begin
  mSteps := GState.Playing.Steps.Bookmarks;
  if GState.Step < 1 then
  begin
    Exit;
  end;
  GState.Playing.Steps.MoveBefore(mSteps[GState.Step].Id, mSteps[GState.Step - 1].Id);
  Dec(GState.Step);
  SaveTour(GState.Playing);
end;

class procedure TAtlasIdeTours.Press(AButton: TAtlasTourButton);
begin
  if not GState.Running or (GState.Ide = nil) or (GState.Step < 0) or (GState.Playing.Count = 0) then
  begin
    HideBar;
    Exit;
  end;
  case AButton of
    TAtlasTourButton.Previous:
      Dec(GState.Step);
    TAtlasTourButton.Next:
      Inc(GState.Step);
    TAtlasTourButton.Earlier:
      MoveEarlier;
    TAtlasTourButton.Edit:
      EditStep;
    TAtlasTourButton.Remove:
      RemoveStep;
    TAtlasTourButton.Close:
      begin
        HideBar;
        Exit;
      end;
  end;
  SyncRecording;
  ShowStep;
end;

class function TAtlasIdeTours.Playing(out ATour: TAtlasTour): Integer;
begin
  ATour := GState.Playing;
  Result := GState.Step;
end;

class function TAtlasIdeTours.BarView(const ATour: TAtlasTour; AStep: Integer): TAtlasTourBarView;
var
  mStep: Integer;
begin
  Result := Default(TAtlasTourBarView);
  mStep := TAtlasTours.Clamp(AStep, ATour.Count);
  if mStep < 0 then
  begin
    Exit;
  end;
  Result.Title := TAtlasMarksTexts.Fmt(TAtlasMarksTextId.TourTitle, [ATour.Name, mStep + 1, ATour.Count]);
  Result.Text := ATour.Steps.Bookmarks[mStep].Name;
  Result.Lost := ATour.Steps.Bookmarks[mStep].Lost;
  if Result.Lost then
  begin
    Result.Text := TAtlasMarksTexts.Fmt(TAtlasMarksTextId.TourLost, [Result.Text]);
  end;
  Result.CanPrevious := mStep > 0;
  Result.CanNext := mStep < ATour.Count - 1;
end;

end.
