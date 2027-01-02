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
unit Atlas.IDE.Bookmarks.Marks.Internals.TourService;

interface

uses
  System.SysUtils,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Contract.Services,
  Atlas.IDE.Bookmarks.Marks.Internals.Tours;

type
  /// <summary>Code-Rundgänge (#2551): aufnehmen, abspielen, bearbeiten und löschen.</summary>
  TAtlasIdeTours = class(TInterfacedObject, IAtlasTours)
  private type
    /// <summary>Zustand zwischen Start und Release.</summary>
    TState = record
      /// <summary>Dienste von Base.</summary>
      Base: TAtlasMarksBase;
      /// <summary>Editor, Dialoge und Leiste.</summary>
      Ide: IAtlasMarksIde;
      /// <summary>Zwischen Start und Release.</summary>
      Running: Boolean;
      /// <summary>Rundgang, an den „Stelle hinzufügen“ anhängt; FileName = '' ohne.</summary>
      Recording: TAtlasTour;
      /// <summary>Gezeigter Rundgang; ohne Schritte keiner.</summary>
      Playing: TAtlasTour;
      /// <summary>Gezeigter Schritt; -1 ohne.</summary>
      Step: Integer;
    end;
  private
    /// <summary>Dienste, Aufnahme und gezeigter Rundgang; leer ohne Start.</summary>
    FState: TState;
    /// <summary>Zeigt AText in der Meldungsansicht.</summary>
    procedure Say(const AText: string);
    /// <summary>Projekt zu AFileName, sonst das aktive; '' ohne.</summary>
    function ProjectOf(const AFileName: string): string;
    /// <summary>Datei und Zeile der Schreibmarke; sonst Meldung und False.</summary>
    function ActivePlace(out AFileName: string; out ALine: Integer): Boolean;
    /// <summary>Speichert ATour; sonst Meldung und False.</summary>
    function SaveTour(const ATour: TAtlasTour): Boolean;
    /// <summary>Versteckt die Leiste und beendet das Abspielen.</summary>
    procedure HideBar;
    /// <summary>Schritt FState.Step zeigen: Stelle wiederfinden, hinspringen, Leiste auffrischen.</summary>
    procedure ShowStep;
    /// <summary>Gleiche Datei wie der aufgenommene Rundgang: Änderungen der Leiste auch dort.</summary>
    procedure SyncRecording;
    /// <summary>Palette über die Rundgänge von AProject; AOpen bekommt den Index.</summary>
    procedure PickTour(const ATours: TArray<TAtlasTour>; const AOpen: TProc<string>);
    /// <summary>Rundgänge des Projekts der Schreibmarke (sonst des aktiven); ohne: Meldung.</summary>
    function ProjectTours(out ATours: TArray<TAtlasTour>): Boolean;
    /// <summary>Knopf „Bearbeiten“: Erklärtext des Schritts erfragen und speichern.</summary>
    procedure EditStep;
    /// <summary>Knopf „Entfernen“: Schritt aus dem Rundgang nehmen und speichern.</summary>
    procedure RemoveStep;
    /// <summary>Knopf „Früher“: Schritt vor den vorigen stellen und speichern.</summary>
    procedure MoveEarlier;
  public
    /// <inheritdoc/>
    procedure Start(const ABase: TAtlasMarksBase; const AIde: IAtlasMarksIde);
    /// <inheritdoc/>
    procedure Release;
    /// <inheritdoc/>
    function Running: Boolean;
    /// <inheritdoc/>
    procedure RecordTour;
    /// <inheritdoc/>
    procedure AddStep;
    /// <inheritdoc/>
    procedure PlayTour;
    /// <inheritdoc/>
    procedure DeleteTour;
    /// <summary>Knopf der Leiste bzw. Esc.</summary>
    procedure Press(AButton: TAtlasTourButton);
    /// <summary>Gezeigter Rundgang (Count = 0 ohne) und sein Schritt (-1 ohne).</summary>
    function Playing(out ATour: TAtlasTour): Integer;
    /// <summary>Stand der Leiste zum Schritt AStep von ATour.</summary>
    function BarView(const ATour: TAtlasTour; AStep: Integer): TAtlasTourBarView;
  end;

implementation

uses
  System.DateUtils,
  Atlas.Plugin.Calls.Optional,
  Atlas.Text.PathKeys,
  Atlas.IDE.Bookmarks.Marks.Internals.Store,
  Atlas.IDE.Bookmarks.Marks.Internals.Texts;

{ TAtlasIdeTours }

procedure TAtlasIdeTours.Say(const AText: string);
begin
  TAtlasCalls.Send(FState.Base.Message, AText);
end;

function NowUtc: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

function TAtlasIdeTours.ProjectOf(const AFileName: string): string;
begin
  Result := '';
  if Assigned(FState.Base.ProjectOf) then
  begin
    Result := FState.Base.ProjectOf(AFileName);
  end;
end;

function TAtlasIdeTours.ActivePlace(out AFileName: string; out ALine: Integer): Boolean;
begin
  Result := FState.Running and (FState.Ide <> nil) and FState.Ide.ActiveFile(AFileName, ALine) and
    (AFileName <> '');
  if not Result and FState.Running then
  begin
    Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.TourNoEditor));
  end;
end;

function TAtlasIdeTours.SaveTour(const ATour: TAtlasTour): Boolean;
begin
  Result := TAtlasTours.Save(ATour);
  if not Result then
  begin
    Say(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.TourSaveFailed, [ATour.Name]));
  end;
end;

procedure TAtlasIdeTours.HideBar;
begin
  FState.Playing := Default(TAtlasTour);
  FState.Step := -1;
  if FState.Ide <> nil then
  begin
    FState.Ide.HideTourBar;
  end;
end;

procedure TAtlasIdeTours.ShowStep;
var
  mMark: TAtlasBookmark;
  mText: string;
begin
  FState.Step := TAtlasTours.Clamp(FState.Step, FState.Playing.Count);
  if FState.Step < 0 then
  begin
    Say(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.TourEmpty, [FState.Playing.Name]));
    HideBar;
    Exit;
  end;
  mMark := FState.Playing.Steps.Bookmarks[FState.Step];
  mText := FState.Base.TextOf(mMark.FileName);
  // Erst wiederfinden (auch für den Hinweis „nicht gefunden“); geänderte Zeilen bleiben bis zum nächsten Speichern
  // im Speicher.
  if mText <> '' then
  begin
    FState.Playing.Steps.Relocate(mMark.FileName, mText);
  end
  else
  begin
    // Leer heißt: Datei fehlt (oder ist leer); ihre Schritte sind dann nicht zu finden.
    FState.Playing.Steps.LoseFile(mMark.FileName);
  end;
  mMark := FState.Playing.Steps.Bookmarks[FState.Step];
  if Assigned(FState.Base.Open) and ((mText <> '') or FileExists(mMark.FileName)) then
  begin
    FState.Base.Open(mMark.FileName, mMark.Line);
  end;
  FState.Ide.ShowTourBar(BarView(FState.Playing, FState.Step), Press);
end;

procedure TAtlasIdeTours.SyncRecording;
begin
  if TPathKeys.Same(FState.Recording.FileName, FState.Playing.FileName) then
  begin
    FState.Recording := FState.Playing;
  end;
end;

procedure TAtlasIdeTours.Start(const ABase: TAtlasMarksBase; const AIde: IAtlasMarksIde);
begin
  FState := Default(TState);
  FState.Base := ABase;
  FState.Ide := AIde;
  FState.Step := -1;
  FState.Running := True;
end;

procedure TAtlasIdeTours.Release;
begin
  if FState.Running then
  begin
    HideBar;
  end;
  FState := Default(TState);
  FState.Step := -1;
end;

function TAtlasIdeTours.Running: Boolean;
begin
  Result := FState.Running;
end;

procedure TAtlasIdeTours.RecordTour;
var
  mFileName, mName, mProject: string;
  mLine: Integer;
begin
  if not ActivePlace(mFileName, mLine) then
  begin
    Exit;
  end;
  mName := FState.Recording.Name;
  if not FState.Ide.AskText(TAtlasMarksTexts.Text(TAtlasMarksTextId.TourAskName), mName) or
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
  TAtlasTours.LoadTour(mProject, TAtlasTours.FileFor(mProject, mName), FState.Recording);
  Say(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.TourRecording, [FState.Recording.Name]));
end;

procedure TAtlasIdeTours.AddStep;
var
  mFileName, mText, mStep: string;
  mLine: Integer;
begin
  if not ActivePlace(mFileName, mLine) then
  begin
    Exit;
  end;
  if FState.Recording.FileName = '' then
  begin
    RecordTour;
    if FState.Recording.FileName = '' then
    begin
      Exit;
    end;
  end;
  mStep := '';
  if not FState.Ide.AskText(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.TourAskStep, [FState.Recording.Count + 1,
    FState.Recording.Name, ExtractFileName(mFileName), mLine + 1]), mStep) or (Trim(mStep) = '') then
  begin
    Exit;
  end;
  mText := FState.Base.TextOf(mFileName);
  FState.Recording.Steps.Add(mFileName, mText, mLine, mStep, NowUtc);
  if SaveTour(FState.Recording) then
  begin
    Say(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.TourStepAdded, [FState.Recording.Count, FState.Recording.Name]));
  end;
  // Läuft derselbe Rundgang, kennt die Leiste den neuen Schritt.
  if TPathKeys.Same(FState.Recording.FileName, FState.Playing.FileName) then
  begin
    FState.Playing := FState.Recording;
    FState.Ide.ShowTourBar(BarView(FState.Playing, FState.Step), Press);
  end;
end;

procedure TAtlasIdeTours.PickTour(const ATours: TArray<TAtlasTour>; const AOpen: TProc<string>);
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
  FState.Ide.ShowPalette(mPicks, AOpen);
end;

function TAtlasIdeTours.ProjectTours(out ATours: TArray<TAtlasTour>): Boolean;
var
  mFileName, mProject: string;
  mLine: Integer;
begin
  ATours := nil;
  mProject := '';
  if (FState.Ide <> nil) and FState.Ide.ActiveFile(mFileName, mLine) then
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

procedure TAtlasIdeTours.PlayTour;
var
  mTours: TArray<TAtlasTour>;
begin
  if not FState.Running or (FState.Ide = nil) or not ProjectTours(mTours) then
  begin
    Exit;
  end;
  PickTour(mTours,
    procedure(AId: string)
    var
      mIndex: Integer;
    begin
      mIndex := StrToIntDef(AId, -1);
      if not FState.Running or (mIndex < 0) or (mIndex > High(mTours)) then
      begin
        Exit;
      end;
      FState.Playing := mTours[mIndex];
      FState.Step := 0;
      ShowStep;
    end);
end;

procedure TAtlasIdeTours.DeleteTour;
var
  mTours: TArray<TAtlasTour>;
begin
  if not FState.Running or (FState.Ide = nil) or not ProjectTours(mTours) then
  begin
    Exit;
  end;
  PickTour(mTours,
    procedure(AId: string)
    var
      mIndex: Integer;
    begin
      mIndex := StrToIntDef(AId, -1);
      if not FState.Running or (mIndex < 0) or (mIndex > High(mTours)) or
        not FState.Ide.Confirm(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.TourDeleteConfirm, [mTours[mIndex].Name])) then
      begin
        Exit;
      end;
      TAtlasTours.Delete(mTours[mIndex]);
      if TPathKeys.Same(FState.Playing.FileName, mTours[mIndex].FileName) then
      begin
        HideBar;
      end;
      if TPathKeys.Same(FState.Recording.FileName, mTours[mIndex].FileName) then
      begin
        FState.Recording := Default(TAtlasTour);
      end;
    end);
end;

procedure TAtlasIdeTours.EditStep;
var
  mText: string;
begin
  mText := FState.Playing.Steps.Bookmarks[FState.Step].Name;
  if FState.Ide.AskText(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.TourAskEdit, [FState.Step + 1]), mText) and
    FState.Playing.Steps.Rename(FState.Playing.Steps.Bookmarks[FState.Step].Id, mText) then
  begin
    SaveTour(FState.Playing);
  end;
end;

procedure TAtlasIdeTours.RemoveStep;
begin
  FState.Playing.Steps.Remove(FState.Playing.Steps.Bookmarks[FState.Step].Id);
  SaveTour(FState.Playing);
end;

procedure TAtlasIdeTours.MoveEarlier;
var
  mSteps: TArray<TAtlasBookmark>;
begin
  mSteps := FState.Playing.Steps.Bookmarks;
  if FState.Step < 1 then
  begin
    Exit;
  end;
  FState.Playing.Steps.MoveBefore(mSteps[FState.Step].Id, mSteps[FState.Step - 1].Id);
  Dec(FState.Step);
  SaveTour(FState.Playing);
end;

procedure TAtlasIdeTours.Press(AButton: TAtlasTourButton);
begin
  if not FState.Running or (FState.Ide = nil) or (FState.Step < 0) or (FState.Playing.Count = 0) then
  begin
    HideBar;
    Exit;
  end;
  case AButton of
    TAtlasTourButton.Previous:
      Dec(FState.Step);
    TAtlasTourButton.Next:
      Inc(FState.Step);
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

function TAtlasIdeTours.Playing(out ATour: TAtlasTour): Integer;
begin
  ATour := FState.Playing;
  Result := FState.Step;
end;

function TAtlasIdeTours.BarView(const ATour: TAtlasTour; AStep: Integer): TAtlasTourBarView;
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
