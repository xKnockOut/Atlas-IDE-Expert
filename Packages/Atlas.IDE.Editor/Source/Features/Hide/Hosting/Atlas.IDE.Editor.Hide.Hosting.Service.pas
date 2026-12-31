/// <summary>„Ausblenden“ direkt am Element in der IDE: Menü, Ausführen über Kommentar, Teamdatei oder Einstellung,
/// Rückgängig (#628).</summary>
/// <remarks>
/// - Rechtsklick auf ein überlagertes Element (Code Lens, Inlay-Hint,
///   Blockende-Beschriftung) öffnet statt des Kontextmenüs der IDE das Menü
///   zum Element (IAtlasEditorElements.SetOverlayMenu). Für Elemente im Text und in
///   der Rinne (Befund, Klammerfarben, Notiz …) bleibt das Kontextmenü der IDE;
///   dort steht im Atlas-Untermenü „Element ausblenden …“ für die Stelle des
///   Rechtsklicks. Strg+. (Einstellung HideElementKey) öffnet das Menü für die
///   Elemente der Zeile mit der Schreibmarke; ohne Element geht die Taste an
///   die IDE weiter (IDE Insight).
/// - Ausführen (Plan aus Atlas.Plugin.Editor.Hide): Unterdrückungskommentar in den
///   Puffer (ein Rückgängig-Schritt der IDE), Eintrag "hidden" in .atlas
///   (angelegt mit Gerüst, wenn es noch keine gibt) oder die Einstellung aus
///   (gespeichert; ein Sitzungswert der Schnellschalter fällt dabei weg).
/// - Danach „Ausgeblendet · Rückgängig“ (TAtlasHideNoticeWindow) unter dem
///   Element, über die Benachrichtigungszentrale (#601, Quelle "hidden"):
///   „nur sammeln“ zeigt nichts, die Meldung mit „Rückgängig“ steht in der
///   Liste. Rückgängig nimmt genau diesen Schritt zurück.
/// - „Einstellungen dazu …“ ruft OnShowSetting (setzt die Komposition:
///   Tools › Optionen › Atlas mit markierter Zeile).
/// - HideSetting und ShowSetting nehmen nur einen Schlüssel: So nutzen auch
///   Bereiche der Willkommensseite (#767) denselben Weg.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Editor.Hide.Hosting.Service;

interface

uses
  System.SysUtils,
  System.Types,
  System.Classes,
  Atlas.Plugin.Editor.Hide,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Editor.Hide.Contract,
  Atlas.IDE.Editor.Hide.Hosting.Popup,
  Atlas.IDE.Editor.Hide.Hosting.Steps;

type
  /// <summary>Ausblenden am Element in der IDE: Menü, Ausführen und Rückgängig.</summary>
  TAtlasIdeHide = class
  private class var
    FInstance: TAtlasIdeHide;
    FOnShowSetting: TProc<string>;
    FTeamFile: IAtlasHideTeamFile;
    FElements: IAtlasEditorElements;
  private
    FMenu: TAtlasHideMenu;
    FNotice: TAtlasHideNoticeWindow;
    FSteps: TAtlasHideSteps;
    /// <summary>Nummer des Schritts, den der Hinweis gerade zeigt; 0 ohne.</summary>
    FNoticeStep: Integer;
    FWhere: TPoint;
    /// <summary>Führt die Wahl AChoice aus bzw. öffnet die Einstellung dazu; meldet Erfolg oder Ablehnung.</summary>
    procedure Choose(AChoice: TAtlasHideChoice);
    /// <summary>„Rückgängig“ im Hinweis: nimmt den gezeigten Schritt zurück.</summary>
    procedure NoticeUndo(Sender: TObject);
    /// <summary>Nimmt den Schritt AId zurück und meldet das Ergebnis; schon zurückgenommen: nichts.</summary>
    procedure UndoById(AId: Integer);
    /// <summary>Merkt AStep für „Rückgängig“ und meldet das Ausblenden mit ADetail.</summary>
    procedure Done(const AStep: TAtlasHideStep; const ADetail: string);
    /// <summary>Meldet die Ablehnung AText als Benachrichtigung bzw. Hinweis; leer nichts.</summary>
    procedure Refused(const AText: string);
    /// <summary>Zeigt den Hinweis mit ATitle und ADetail in der Editorschrift an der gemerkten Stelle.</summary>
    procedure Notice(const ATitle, ADetail: string; ACanUndo: Boolean);
    /// <summary>Führt die Wahl AChoice nach dem Plan aus; AStep ist der Schritt, ADetail der Text für den
    /// Hinweis.</summary>
    function Run(const AChoice: TAtlasHideChoice; out AStep: TAtlasHideStep; out ADetail: string): Boolean;
    /// <summary>Schreibt den Unterdrückungskommentar nach APlan in den Puffer; False, wenn die Datei nicht oben oder
    /// schreibgeschützt ist.</summary>
    function RunText(const APlan: TAtlasHidePlan; out AStep: TAtlasHideStep; out ADetail: string): Boolean;
    /// <summary>Trägt die Stelle aus APlan in die Teamdatei ein; ADetail nennt bei Fehlschlag den Grund.</summary>
    class function RunTeamFile(const APlan: TAtlasHidePlan; out AStep: TAtlasHideStep; out ADetail: string): Boolean;
      static;
    /// <summary>Schaltet die Einstellung AKey aus und merkt den alten Wert in AStep.</summary>
    class function RunSetting(const AKey: string; out AStep: TAtlasHideStep; out ADetail: string): Boolean; static;
    /// <summary>Nimmt AStep zurück (Kommentar, Teameintrag oder Einstellung); False, wenn es nicht mehr geht.</summary>
    class function UndoStep(const AStep: TAtlasHideStep): Boolean; static;
    /// <summary>Text zur Ablehnung ARefusal (kein Projekt, außerhalb, schon ausgeblendet).</summary>
    class function RefusalText(ARefusal: TAtlasHideRefusal): string; static;
    /// <summary>Begründung, warum der Eintrag in die Teamdatei nicht ging.</summary>
    class function TeamFileFailureText(AFailure: TAtlasHideTeamFileFailure; const AError: string): string; static;
    /// <summary>Beschriftung der Einstellung AKey; ohne Beschriftung der Schlüssel.</summary>
    class function SettingCaption(const AKey: string): string; static;
    /// <summary>Gleicht nach einer Änderung die IDE ab, vergisst die Elemente und zeichnet neu.</summary>
    class procedure Applied; static;
  public
    /// <summary>Menü, dessen Wahl nach dem Schließen ausgeführt wird.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Startet das Ausblenden; ATeamFile schreibt die Einträge der Teamdatei .atlas, AElements kennt die
    /// gezeichneten Elemente.</summary>
    class procedure Start(const ATeamFile: IAtlasHideTeamFile; const AElements: IAtlasEditorElements); static;
    /// <summary>Meldet das Overlay-Menü ab und gibt alles frei.</summary>
    class procedure Stop; static;
    /// <summary>Menü zu ATargets an der Bildschirmstelle APoint.</summary>
    class procedure ShowMenu(const ATargets: TArray<TAtlasHideTarget>; const APoint: TPoint); static;
    /// <summary>Strg+.: Menü für die Elemente der Zeile mit der Schreibmarke; False ohne Element.</summary>
    class function ShowForCaret: Boolean; static;
    /// <summary>Befehl „Element ausblenden …“ (Palette, Atlas-Untermenü): Stelle des letzten Rechtsklicks, sonst
    /// die Zeile mit der Schreibmarke; ohne Element ein Hinweis.</summary>
    class procedure ShowForCommand; static;
    /// <summary>Einstellung AKey ausschalten mit „Ausgeblendet · Rückgängig“ an APoint (#767); False, wenn sie
    /// schon aus ist oder es sie nicht gibt.</summary>
    class function HideSetting(const AKey: string; const APoint: TPoint): Boolean; static;
    /// <summary>Optionsseite mit der Einstellung AKey (OnShowSetting).</summary>
    class procedure ShowSetting(const AKey: string); static;
    /// <summary>Nimmt den Schritt AId zurück, sofern das nicht schon geschehen ist.</summary>
    class procedure Undo(AId: Integer); static;
    /// <summary>Öffnet eine Einstellung auf der Optionsseite; setzt die Komposition.</summary>
    class property OnShowSetting: TProc<string> read FOnShowSetting write FOnShowSetting;
  end;

implementation

uses
  Winapi.Windows,
  Vcl.Controls,
  Vcl.Forms,
  ToolsAPI,
  ToolsAPI.Editor,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Sources,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.Hide.Hosting.Texts,
  Atlas.Vcl.Popup.Window,
  Atlas.Plugin.Editor.Settings,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Editor.Caret;

{ TAtlasIdeHide }

constructor TAtlasIdeHide.Create;
begin
  inherited Create;
  FSteps := TAtlasHideSteps.Create;
  FMenu := TAtlasHideMenu.Create(nil);
  FMenu.OnChoose :=
    procedure(AChoice: TAtlasHideChoice)
    begin
      // Erst nach dem Schließen des Menüs: Ein Dialog oder das Schreiben in den Puffer soll nicht im Menü laufen.
      TAtlasMainThread.ForceQueue(TAtlasFeature.Hide,
        procedure
        begin
          if FInstance <> nil then
          begin
            TAtlasGuard.Run(TAtlasFeature.Hide,
              procedure
              begin
                FInstance.Choose(AChoice);
              end);
          end;
        end);
    end;
end;

destructor TAtlasIdeHide.Destroy;
begin
  FNotice.Free;
  FMenu.Free;
  FSteps.Free;
  inherited Destroy;
end;

procedure TAtlasIdeHide.Choose(AChoice: TAtlasHideChoice);
var
  mStep: TAtlasHideStep;
  mDetail: string;
begin
  if AChoice.Settings then
  begin
    ShowSetting(AChoice.Target.SettingKey);
    Exit;
  end;
  if Run(AChoice, mStep, mDetail) then
  begin
    Done(mStep, mDetail);
  end
  else
  begin
    Refused(mDetail);
  end;
end;

procedure TAtlasIdeHide.NoticeUndo(Sender: TObject);
begin
  UndoById(FNoticeStep);
end;

procedure TAtlasIdeHide.UndoById(AId: Integer);
var
  mStep: TAtlasHideStep;
begin
  if not FSteps.Take(AId, mStep) then
  begin
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.Hide,
    procedure
    var
      Ok: Boolean;
    begin
      try
        Ok := UndoStep(mStep);
      except
        on E: Exception do
        begin
          TAtlasGuard.Log('Ausblenden: Rückgängig fehlgeschlagen (' + E.ClassName + ')');
          Ok := False;
        end;
      end;
      if Ok then
      begin
        Notice('', TAtlasHideTexts.Text(TAtlasHideTextId.HideUndone), False);
      end
      else
      begin
        Notice('', TAtlasHideTexts.Text(TAtlasHideTextId.HideUndoFailed), False);
      end;
    end);
end;

procedure TAtlasIdeHide.Done(const AStep: TAtlasHideStep; const ADetail: string);
var
  mMode: TAtlasNotificationMode;
  mAction: TAtlasNotificationAction;
  mId: Integer;
begin
  // Jede Meldung nimmt ihren eigenen Schritt zurück, auch wenn danach weitere kamen (#4580).
  mId := FSteps.Add(AStep);
  mAction.Caption := TAtlasHideTexts.Text(TAtlasHideTextId.HideUndo);
  mAction.Run :=
    procedure
    begin
      TAtlasIdeHide.Undo(mId);
    end;
  // Anonym: kein Dateiname, kein Quelltext.
  TAtlasGuard.Log('Element ausgeblendet (#628)');
  mMode := TAtlasNotificationCenter.Default.Notify(TAtlasNotificationSources.cHidden, TAtlasNotificationSeverity.Info,
    TAtlasHideTexts.Text(TAtlasHideTextId.HideNotice), ADetail, [mAction]);
  if mMode = TAtlasNotificationMode.Show then
  begin
    FNoticeStep := mId;
    Notice(TAtlasHideTexts.Text(TAtlasHideTextId.HideNotice), ADetail, True);
  end;
end;

procedure TAtlasIdeHide.Refused(const AText: string);
begin
  if AText = '' then
  begin
    Exit;
  end;
  if TAtlasNotificationCenter.Default.Notify(TAtlasNotificationSources.cHidden, TAtlasNotificationSeverity.Info,
    TAtlasStrings.Text(TAtlasTextId.HideElementCommand), AText) = TAtlasNotificationMode.Show then
  begin
    Notice('', AText, False);
  end;
end;

procedure TAtlasIdeHide.Notice(const ATitle, ADetail: string; ACanUndo: Boolean);
var
  mFontName: string;
  mFontSize: Integer;
  mEditors: IOTAEditorServices;
begin
  if FNotice = nil then
  begin
    FNotice := TAtlasHideNoticeWindow.Create(nil);
    FNotice.OnUndo := NoticeUndo;
  end;
  mFontName := FNotice.Font.Name;
  mFontSize := 10;
  if Supports(BorlandIDEServices, IOTAEditorServices, mEditors) and (mEditors.EditOptions <> nil) then
  begin
    mFontName := mEditors.EditOptions.FontName;
    mFontSize := mEditors.EditOptions.FontSize;
  end;
  FNotice.Colors := TAtlasIdeStyle.Colors;
  FNotice.SetScaling(TAtlasPopupWindow.MonitorPPI(FWhere), 1, mFontName, mFontSize);
  FNotice.ShowNotice(ATitle, ADetail, ACanUndo, FWhere);
end;

function TAtlasIdeHide.Run(const AChoice: TAtlasHideChoice; out AStep: TAtlasHideStep; out ADetail: string): Boolean;
var
  mPlan: TAtlasHidePlan;
  mRefusal: TAtlasHideRefusal;
  mText, mFolder, mTeamFile: string;
  mView: IOTAEditView;
begin
  AStep := Default(TAtlasHideStep);
  ADetail := '';
  mText := '';
  mView := TAtlasEditorBuffer.TopSourceView;
  if (mView <> nil) and TPathKeys.Same(mView.Buffer.FileName, AChoice.Target.FileName) then
  begin
    mText := TAtlasEditorBuffer.Text(mView.Buffer);
  end;
  mFolder := FTeamFile.Folder(mTeamFile);
  Result := TAtlasHide.Plan(AChoice.Target, AChoice.Scope, mText, mFolder, mPlan, mRefusal);
  if not Result then
  begin
    ADetail := RefusalText(mRefusal);
    Exit;
  end;
  case mPlan.Kind of
    TAtlasHideKind.LineComment, TAtlasHideKind.FileComment:
      Result := RunText(mPlan, AStep, ADetail);
    TAtlasHideKind.TeamFile:
      Result := RunTeamFile(mPlan, AStep, ADetail);
  else
    Result := RunSetting(mPlan.SettingKey, AStep, ADetail);
  end;
end;

class function TAtlasIdeHide.RunTeamFile(const APlan: TAtlasHidePlan; out AStep: TAtlasHideStep;
  out ADetail: string): Boolean;
var
  mFileName, mError: string;
  mFailure: TAtlasHideTeamFileFailure;
begin
  AStep := Default(TAtlasHideStep);
  ADetail := '';
  Result := FTeamFile.Add(APlan.Place.Setting, APlan.Place.FileName, APlan.Place.Anchor, mFileName, mFailure, mError);
  if not Result then
  begin
    ADetail := TeamFileFailureText(mFailure, mError);
    Exit;
  end;
  Applied;
  AStep.Kind := TAtlasHideKind.TeamFile;
  AStep.FileName := mFileName;
  AStep.Place := APlan.Place;
  ADetail := TAtlasHideTexts.Fmt(TAtlasHideTextId.HideDoneTeamFile,
    [TAtlasHideMenu.ElementName(APlan.Target.Element, False), APlan.Place.FileName]);
end;

class function TAtlasIdeHide.RunSetting(const AKey: string; out AStep: TAtlasHideStep; out ADetail: string): Boolean;
var
  mStored: TAtlasPluginSettings;
  mValue: Boolean;
begin
  mValue := False;
  AStep := Default(TAtlasHideStep);
  AStep.Kind := TAtlasHideKind.Setting;
  AStep.Key := AKey;
  mStored := TAtlasEditorSettings.Stored;
  AStep.HadSession := TAtlasEditorSettings.SessionValue(AKey, mValue) and mValue;
  AStep.SessionValue := mValue;
  AStep.Changed := TAtlasHide.SwitchOff(mStored, AKey, AStep.OldValue);
  if not AStep.Changed and not AStep.HadSession then
  begin
    ADetail := TAtlasHideTexts.Text(TAtlasHideTextId.HideRefusedAlready);
    Exit(False);
  end;
  if AStep.Changed then
  begin
    TAtlasEditorSettings.Update(mStored);
  end;
  // Ein Schnellschalter „an für diese Sitzung“ hielte das Element sonst sichtbar.
  if AStep.HadSession then
  begin
    TAtlasEditorSettings.DropSessionValue(AKey);
  end;
  Applied;
  ADetail := TAtlasHideTexts.Fmt(TAtlasHideTextId.HideDoneSetting, [SettingCaption(AKey)]);
  Result := True;
end;

class function TAtlasIdeHide.TeamFileFailureText(AFailure: TAtlasHideTeamFileFailure; const AError: string): string;
begin
  case AFailure of
    TAtlasHideTeamFileFailure.TeamFileOff:
      Result := TAtlasHideTexts.Text(TAtlasHideTextId.HideRefusedTeamFileOff);
    TAtlasHideTeamFileFailure.NoProject:
      Result := TAtlasHideTexts.Text(TAtlasHideTextId.HideRefusedNoProject);
    TAtlasHideTeamFileFailure.WriteFailed:
      Result := TAtlasHideTexts.Fmt(TAtlasHideTextId.HideFailed, [AError]);
  else
    Result := TAtlasHideTexts.Text(TAtlasHideTextId.HideRefusedAlready);
  end;
end;

class function TAtlasIdeHide.RefusalText(ARefusal: TAtlasHideRefusal): string;
begin
  case ARefusal of
    TAtlasHideRefusal.NoProjectFolder:
      Result := TAtlasHideTexts.Text(TAtlasHideTextId.HideRefusedNoProject);
    TAtlasHideRefusal.OutsideProject:
      Result := TAtlasHideTexts.Text(TAtlasHideTextId.HideRefusedOutside);
  else
    Result := TAtlasHideTexts.Text(TAtlasHideTextId.HideRefusedAlready);
  end;
end;

class function TAtlasIdeHide.SettingCaption(const AKey: string): string;
begin
  Result := TAtlasEditorSettings.ToggleCaption(AKey);
  if Result = '' then
  begin
    Result := AKey;
  end;
end;

class procedure TAtlasIdeHide.Applied;
begin
  // Wie die Schnellschalter: Strukturhervorhebung der IDE abgleichen, Treffer vergessen, neu zeichnen.
  TAtlasEditorSettings.SyncIde;
  if FElements <> nil then
  begin
    FElements.Reset;
  end;
end;

class procedure TAtlasIdeHide.Start(const ATeamFile: IAtlasHideTeamFile; const AElements: IAtlasEditorElements);
begin
  if FInstance <> nil then
  begin
    Exit;
  end;
  FTeamFile := ATeamFile;
  FElements := AElements;
  FInstance := TAtlasIdeHide.Create;
  FElements.SetOverlayMenu(
    procedure(const ATargets: TArray<TAtlasHideTarget>; const AScreen: TPoint)
    begin
      TAtlasGuard.Run(TAtlasFeature.Hide,
        procedure
        begin
          ShowMenu(ATargets, AScreen);
        end);
    end);
end;

class procedure TAtlasIdeHide.Stop;
begin
  if FElements <> nil then
  begin
    FElements.SetOverlayMenu(nil);
  end;
  FreeAndNil(FInstance);
  FTeamFile := nil;
  FElements := nil;
end;

function TAtlasIdeHide.RunText(const APlan: TAtlasHidePlan; out AStep: TAtlasHideStep; out ADetail: string): Boolean;
var
  mView: IOTAEditView;
  mText, mChanged: string;
  mLines: TArray<string>;
  mOffset: Integer;
begin
  AStep := Default(TAtlasHideStep);
  Result := False;
  mView := TAtlasEditorBuffer.TopSourceView;
  if (mView = nil) or not TPathKeys.Same(mView.Buffer.FileName, APlan.Target.FileName) or mView.Buffer.IsReadOnly then
  begin
    ADetail := TAtlasHideTexts.Fmt(TAtlasHideTextId.HideFailed, [ExtractFileName(APlan.Target.FileName)]);
    Exit;
  end;
  mText := TAtlasEditorBuffer.Text(mView.Buffer);
  mOffset := APlan.Insert.OffsetIn(mText);
  TAtlasEditorSnapshots.ReplaceText(mView.Buffer, mText, mOffset, 0, APlan.Insert.Text);
  AStep.Kind := APlan.Kind;
  AStep.Insert := APlan.Insert;
  AStep.FileName := APlan.Target.FileName;
  // Zeige die Kommentarzeile, wie sie jetzt dasteht.
  mChanged := APlan.Insert.ApplyTo(mText);
  mLines := TTextLines.SplitLines(mChanged);
  ADetail := '';
  if (APlan.Insert.Line >= 0) and (APlan.Insert.Line <= High(mLines)) then
  begin
    ADetail := TAtlasHideTexts.Fmt(TAtlasHideTextId.HideDoneLineComment, [Trim(mLines[APlan.Insert.Line])]);
  end;
  Result := True;
end;

class function TAtlasIdeHide.UndoStep(const AStep: TAtlasHideStep): Boolean;
var
  mView: IOTAEditView;
  mText, mReverted: string;
  mOffset: Integer;
  mStored: TAtlasPluginSettings;
begin
  Result := False;
  case AStep.Kind of
    TAtlasHideKind.LineComment, TAtlasHideKind.FileComment:
      begin
        mView := TAtlasEditorBuffer.TopSourceView;
        if (mView = nil) or not TPathKeys.Same(mView.Buffer.FileName, AStep.FileName) then
        begin
          Exit;
        end;
        mText := TAtlasEditorBuffer.Text(mView.Buffer);
        if not AStep.Insert.RevertIn(mText, mReverted) then
        begin
          Exit;
        end;
        mOffset := AStep.Insert.OffsetIn(mText);
        TAtlasEditorSnapshots.ReplaceText(mView.Buffer, mText, mOffset, Length(AStep.Insert.Text), '');
      end;
    TAtlasHideKind.TeamFile:
      begin
        if not FTeamFile.Remove(AStep.FileName, AStep.Place.Setting, AStep.Place.FileName,
          AStep.Place.Anchor) then
        begin
          Exit;
        end;
      end;
  else
    begin
      if AStep.Changed then
      begin
        mStored := TAtlasEditorSettings.Stored;
        TAtlasHide.Restore(mStored, AStep.Key, AStep.OldValue);
        TAtlasEditorSettings.Update(mStored);
      end;
      if AStep.HadSession then
      begin
        TAtlasEditorSettings.PutSessionValue(AStep.Key, AStep.SessionValue);
      end;
    end;
  end;
  Applied;
  Result := True;
end;

class procedure TAtlasIdeHide.ShowMenu(const ATargets: TArray<TAtlasHideTarget>; const APoint: TPoint);
begin
  if (FInstance = nil) or (Length(ATargets) = 0) then
  begin
    Exit;
  end;
  FInstance.FWhere := APoint;
  FInstance.FMenu.Build(ATargets);
  FInstance.FMenu.Popup(APoint);
end;

class function TAtlasIdeHide.ShowForCaret: Boolean;
var
  mView: IOTAEditView;
  mTargets: TArray<TAtlasHideTarget>;
begin
  Result := False;
  mView := TAtlasEditorBuffer.TopSourceView;
  if (FInstance = nil) or (mView = nil) then
  begin
    Exit;
  end;
  mTargets := FElements.OnLine(mView.Buffer.FileName, mView.CursorPos.Line - 1);
  if Length(mTargets) = 0 then
  begin
    Exit;
  end;
  ShowMenu(mTargets, TAtlasIdeCaret.BelowLine);
  Result := True;
end;

class procedure TAtlasIdeHide.ShowForCommand;
var
  mView: IOTAEditView;
  mTargets: TArray<TAtlasHideTarget>;
begin
  mView := TAtlasEditorBuffer.TopSourceView;
  if (FInstance = nil) or (mView = nil) then
  begin
    Exit;
  end;
  if FElements.TakeClick(mView.Buffer.FileName, mTargets) then
  begin
    ShowMenu(mTargets, Mouse.CursorPos);
    Exit;
  end;
  if ShowForCaret then
  begin
    Exit;
  end;
  FInstance.FWhere := TAtlasIdeCaret.BelowLine;
  FInstance.Refused(TAtlasHideTexts.Text(TAtlasHideTextId.HideNoElement));
end;

class function TAtlasIdeHide.HideSetting(const AKey: string; const APoint: TPoint): Boolean;
var
  mStep: TAtlasHideStep;
  mDetail: string;
begin
  Result := False;
  if FInstance = nil then
  begin
    Exit;
  end;
  FInstance.FWhere := APoint;
  Result := FInstance.RunSetting(AKey, mStep, mDetail);
  if Result then
  begin
    FInstance.Done(mStep, mDetail);
  end
  else
  begin
    FInstance.Refused(mDetail);
  end;
end;

class procedure TAtlasIdeHide.ShowSetting(const AKey: string);
begin
  if Assigned(FOnShowSetting) then
  begin
    FOnShowSetting(AKey);
  end;
end;

class procedure TAtlasIdeHide.Undo(AId: Integer);
begin
  if FInstance <> nil then
  begin
    FInstance.UndoById(AId);
  end;
end;

end.
