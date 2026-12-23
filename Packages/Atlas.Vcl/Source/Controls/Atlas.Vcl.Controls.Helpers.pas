/// <summary>Kleine gemeinsame Bausteine selbst gebauter Steuerelemente für Base und Module (Aktualisierung erst mit
/// Fenster, Textmaße, Hilfen beim Zeichnen).</summary>
/// <remarks>
/// Kleine Bausteine selbst gebauter Steuerelemente, gemeinsam für Base und Module (Willkommensseite, Tracker,
/// Statusfeld, Gliederung):
/// - WindowOrPending: Kacheln und Bereiche füllen sich erst mit Fenster (Text messen); ohne merken sie sich, dass
///   die Aktualisierung nachzuholen ist.
/// - ClearHot: Hervorhebung beim Verlassen mit der Maus löschen und nur dann neu zeichnen.
/// - SuppressBeep: Enter und Esc in einem Eingabefeld ohne Signalton von Windows.
/// - Remeasure: Inhaltshöhe nach einer neuen Breite neu rechnen und eine Änderung melden.
/// - KeyHandled: CN_KEYDOWN/CN_SYSKEYDOWN an eine eigene Tastenbehandlung geben, bevor die VCL sie verteilt.
/// - NewHiddenSheet: Reiterseite ohne sichtbaren Reiter einhängen (ein sichtbarer braucht das Fenster).
/// - CanFocusNow: Fokus jetzt möglich, auch am Formular. CanFocus prüft das Formular selbst nicht, SetFocus wirft
///   dann EInvalidOperation („kann nicht fokussiert werden“), etwa wenn die IDE ihr Hauptfenster beim Start eines
///   Programms sperrt.
/// - TakeFocus: Fokus nehmen, auch in einer Kachel der Willkommensseite, die nur ein Fenster und kein Formular hat.
/// - OuterHeight: Höhe eines ausgerichteten Teils samt Rand, für die Rechnung, was dem Rest bleibt.
/// - ForgetRemoved: Feld in Notification vergessen, wenn die gemerkte Komponente freigegeben wird.</remarks>
unit Atlas.Vcl.Controls.Helpers;

interface

uses
  Winapi.Messages,
  System.Types,
  System.Classes,
  System.SysUtils,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ComCtrls;

type
  TAtlasControls = record
  public const
    /// <summary>Keine Zeile oder kein Teil hervorgehoben.</summary>
    cNoHot = -1;
  public
    /// <summary>True, wenn AControl oder ein Vorfahr ein Fenster hat, an einem fremden Fenster hängt oder ein
    /// Formular ist; sonst APending := True (nachholen, sobald das Fenster da ist).</summary>
    class function WindowOrPending(AControl: TWinControl; var APending: Boolean): Boolean; static;
    /// <summary>AHot auf cNoHot setzen; war vorher etwas hervorgehoben, AControl neu zeichnen.</summary>
    class procedure ClearHot(AControl: TControl; var AHot: Integer); static;
    /// <summary>Enter (#13) und Esc (#27) in AKey verschlucken, damit Windows nicht piept.</summary>
    class procedure SuppressBeep(var AKey: Char); static;
    /// <summary>AHeight := ANewHeight; bei einer Änderung AChanged rufen.</summary>
    class procedure Remeasure(var AHeight: Integer; ANewHeight: Integer; const AChanged: TProc); static;
    /// <summary>Taste aus AMessage (CN_KEYDOWN oder CN_SYSKEYDOWN) an AHandle(Taste, Umschalttasten) geben; True und
    /// AMessage.Result 1, wenn AHandle sie behandelt hat (dann kein inherited, die IDE sieht sie nicht).</summary>
    class function KeyHandled(var AMessage: TWMKeyDown; const AHandle: TFunc<Word, TShiftState, Boolean>): Boolean;
      static;
    /// <summary>Reiterseite ACaption in APages, Besitzer AOwner, noch ohne sichtbaren Reiter: Ein sichtbarer Reiter
    /// braucht das Fenster des PageControls; der Besitzer zeigt ihn, sobald es da ist (CreateWnd).</summary>
    class function NewHiddenSheet(AOwner: TComponent; APages: TPageControl; const ACaption: string): TTabSheet;
      static;
    /// <summary>Ist AKey Enter: AKey := 0 und AOpen rufen (Eintrag öffnen statt Signalton), Ergebnis True.</summary>
    class function ReturnKey(var AKey: Word; const AOpen: TProc): Boolean; static;
    /// <summary>Tasten einer Liste: Enter ruft AOpen (wie ReturnKey), Strg+C ACopy; die behandelte Taste wird 0.
    /// True, wenn eine der beiden gedrückt war.</summary>
    class function OpenOrCopyKey(var AKey: Word; AShift: TShiftState; const AOpen, ACopy: TProc): Boolean; static;
    /// <summary>Data des gewählten Knotens von ATree als Zahl (Index in die Zeilen des Besitzers); -1 ohne Auswahl.
    /// </summary>
    class function SelectedIndex(ATree: TTreeView): Integer; static;
    /// <summary>Data von ANode als Index in ACount Zeilen des Besitzers; -1 ohne Knoten oder hinter der letzten Zeile
    /// (der Baum wird gerade neu gefüllt).</summary>
    class function RowIndex(ANode: TTreeNode; ACount: Integer): Integer; static;
    /// <summary>AText in die Zwischenablage; ein leerer Text lässt sie, wie sie ist.</summary>
    class procedure CopyText(const AText: string); static;
    /// <summary>Ruft AHandler, wenn er gesetzt ist (Rückruf eines Fensters an seinen Ablauf).</summary>
    class procedure Call(const AHandler: TProc); static;
    /// <summary>Bildschirmpunkt unter der linken unteren Ecke von AControl (dort klappt ein Menü auf).</summary>
    class function BelowLeft(AControl: TControl): TPoint; static;
    /// <summary>Höhe von AControl samt oberem und unterem Rand (mit AlignWithMargins); 0, wenn es verborgen ist.
    /// </summary>
    class function OuterHeight(AControl: TControl): Integer; static;
    /// <summary>Caption von ALabel, wenn es sichtbar ist; sonst ''.</summary>
    class function ShownCaption(ALabel: TCustomLabel): string; static;
    /// <summary>True, wenn SetFocus auf AControl jetzt gelingt: CanFocus, gezeigt, und das Formular darüber
    /// sichtbar und freigegeben (CanFocus prüft das Formular selbst nicht).</summary>
    class function CanFocusNow(AControl: TWinControl): Boolean; static;
    /// <summary>Gibt AControl den Fokus, wenn das jetzt geht, auch in einer Kachel ohne Formular; verborgen
    /// nichts.</summary>
    class procedure TakeFocus(AControl: TWinControl); static;
    /// <summary>Für Notification: Wird AComponent freigegeben (AOperation = opRemove) und ist es AField, wird AField
    /// nil.</summary>
    class procedure ForgetRemoved<T: TComponent>(var AField: T; AComponent: TComponent; AOperation: TOperation);
      static;
  end;

implementation

uses
  Winapi.Windows,
  Vcl.Clipbrd,
  Vcl.Forms;

{ TAtlasControls }

class function TAtlasControls.WindowOrPending(AControl: TWinControl; var APending: Boolean): Boolean;
var
  mControl: TWinControl;
begin
  mControl := AControl;
  while mControl <> nil do
  begin
    if mControl.HandleAllocated or (mControl.ParentWindow <> 0) or (mControl is TCustomForm) then
    begin
      Exit(True);
    end;
    mControl := mControl.Parent;
  end;
  APending := True;
  Result := False;
end;

class procedure TAtlasControls.ClearHot(AControl: TControl; var AHot: Integer);
begin
  if AHot >= 0 then
  begin
    AHot := cNoHot;
    AControl.Invalidate;
  end;
end;

class procedure TAtlasControls.SuppressBeep(var AKey: Char);
begin
  if (AKey = #13) or (AKey = #27) then
  begin
    AKey := #0;
  end;
end;

class procedure TAtlasControls.Remeasure(var AHeight: Integer; ANewHeight: Integer; const AChanged: TProc);
var
  mOldHeight: Integer;
begin
  mOldHeight := AHeight;
  AHeight := ANewHeight;
  if (mOldHeight <> ANewHeight) and Assigned(AChanged) then
  begin
    AChanged();
  end;
end;

class function TAtlasControls.KeyHandled(var AMessage: TWMKeyDown;
  const AHandle: TFunc<Word, TShiftState, Boolean>): Boolean;
begin
  Result := AHandle(AMessage.CharCode, KeyDataToShiftState(AMessage.KeyData));
  if Result then
  begin
    AMessage.Result := 1;
  end;
end;

class function TAtlasControls.NewHiddenSheet(AOwner: TComponent; APages: TPageControl;
  const ACaption: string): TTabSheet;
begin
  Result := TTabSheet.Create(AOwner);
  Result.TabVisible := False;
  Result.PageControl := APages;
  Result.Caption := ACaption;
end;

class function TAtlasControls.ReturnKey(var AKey: Word; const AOpen: TProc): Boolean;
begin
  Result := AKey = VK_RETURN;
  if Result then
  begin
    AKey := 0;
    AOpen();
  end;
end;

class function TAtlasControls.OpenOrCopyKey(var AKey: Word; AShift: TShiftState; const AOpen, ACopy: TProc): Boolean;
begin
  Result := ReturnKey(AKey, AOpen);
  if not Result and (AKey = Ord('C')) and (ssCtrl in AShift) then
  begin
    AKey := 0;
    ACopy();
    Result := True;
  end;
end;

class function TAtlasControls.SelectedIndex(ATree: TTreeView): Integer;
begin
  Result := -1;
  if ATree.Selected <> nil then
  begin
    Result := Integer(NativeInt(ATree.Selected.Data));
  end;
end;

class function TAtlasControls.RowIndex(ANode: TTreeNode; ACount: Integer): Integer;
begin
  Result := -1;
  if (ANode <> nil) and (NativeInt(ANode.Data) < ACount) then
  begin
    Result := Integer(NativeInt(ANode.Data));
  end;
end;

class procedure TAtlasControls.CopyText(const AText: string);
begin
  if AText <> '' then
  begin
    Clipboard.AsText := AText;
  end;
end;

class procedure TAtlasControls.Call(const AHandler: TProc);
begin
  if Assigned(AHandler) then
  begin
    AHandler();
  end;
end;

class function TAtlasControls.BelowLeft(AControl: TControl): TPoint;
begin
  Result := AControl.ClientToScreen(TPoint.Create(0, AControl.Height));
end;

class function TAtlasControls.OuterHeight(AControl: TControl): Integer;
begin
  Result := 0;
  if AControl.Visible then
  begin
    Result := AControl.Height;
    if AControl.AlignWithMargins then
    begin
      Inc(Result, AControl.Margins.Top + AControl.Margins.Bottom);
    end;
  end;
end;

class function TAtlasControls.ShownCaption(ALabel: TCustomLabel): string;
begin
  Result := '';
  if ALabel.Visible then
  begin
    Result := ALabel.Caption;
  end;
end;

class function TAtlasControls.CanFocusNow(AControl: TWinControl): Boolean;
var
  mForm: TCustomForm;
begin
  Result := False;
  if (AControl = nil) or not AControl.Showing or not AControl.CanFocus then
  begin
    Exit;
  end;
  // Wie TWinControl.SetFocus: das oberste Formular (FocusControl, dort SetFocus mit Visible und Enabled).
  mForm := GetParentForm(AControl);
  Result := (mForm <> nil) and mForm.Visible and mForm.Enabled;
end;

class procedure TAtlasControls.TakeFocus(AControl: TWinControl);
begin
  if not AControl.Showing then
  begin
    Exit;
  end;
  if GetParentForm(AControl) = nil then
  begin
    // CanFocus und SetFocus brauchen ein Formular; die Kachel hat nur ein Fenster.
    Winapi.Windows.SetFocus(AControl.Handle);
  end
  else if CanFocusNow(AControl) then
  begin
    AControl.SetFocus;
  end;
end;

class procedure TAtlasControls.ForgetRemoved<T>(var AField: T; AComponent: TComponent; AOperation: TOperation);
begin
  if (AOperation = opRemove) and (AComponent <> nil) and (TComponent(AField) = AComponent) then
  begin
    AField := nil;
  end;
end;

end.
