/// <summary>Liest neue Zeilen aus dem Fenster „Ereignisprotokoll“ der IDE mit (#580).</summary>
/// <remarks>
/// Die Open Tools API meldet Ausgaben von OutputDebugString und Haltepunkt-Meldungen nicht; das Fenster der IDE hat
/// sie. Gesucht wird ein Formular, dessen Name oder Klasse „EventLog“ enthält, darin die erste Liste (TCustomListBox
/// bzw. TCustomListView). Atlas-eigene Dockfenster zählen nicht: Das Atlas-Fenster „Ereignisprotokoll“ heißt nach
/// seiner Kennung AtlasDebugEventLog; mitgelesen schrieb es jede eigene Zeile als neuen Eintrag zurück (Rückkopplung,
/// der Text wuchs um die Zeitstempel der Vorgänger). StartSession merkt die Zeilenzahl und die letzten Zeilen,
/// NewLines liefert nur Zeilen danach; wird die Liste geleert, beginnt es vorn. An der Längengrenze der IDE bleibt die
/// Zahl gleich, dann zeigt der Inhalt, was neu ist (EventFirstNew, #4571). Was gefunden wurde, steht einmal je Sitzung
/// im Diagnoseprotokoll, damit sich eine abweichende IDE erkennen lässt. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.EventLogMirror;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  /// <summary>Komponente nur für die Freigabemeldung: Schließt die IDE ihr Fenster, vergisst der Spiegel die Liste.
  /// </summary>
  TAtlasIdeEventLogMirror = class(TComponent)
  private
    FDebug: TAtlasDebugContext;
    FList: TWinControl;
    FRead: Integer;
    /// <summary>Die letzten der gelesenen Zeilen, höchstens cAtlasEventTailLines.</summary>
    FTail: TArray<string>;
    /// <summary>Liste im Ereignisprotokoll der IDE; ADetails beschreibt die Suche, nil ohne Treffer.</summary>
    function Find(out ADetails: string): TWinControl;
    /// <summary>Anzahl der Zeilen der Liste.</summary>
    function LineCount: Integer;
    /// <summary>Text der Zeile AIndex.</summary>
    function Line(AIndex: Integer): string;
    /// <summary>Merkt die ersten ACount Zeilen als gelesen.</summary>
    procedure Remember(ACount: Integer);
    /// <summary>Folgt der Liste AList und meldet sich für ihre Freigabe an.</summary>
    procedure Follow(AList: TWinControl);
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    /// <summary>Merkt sich die übergebenen Teile; sie gehören der Composition.</summary>
    constructor Create(ADebug: TAtlasDebugContext; AOwner: TComponent); reintroduce;
    destructor Destroy; override;
    /// <summary>Liste suchen, vorhandene Zeilen überspringen; ALog bekommt das Ergebnis der Suche.</summary>
    procedure StartSession(const ALog: TProc<string>);
    /// <summary>Zeilen seit dem letzten Aufruf; ohne gefundene Liste keine.</summary>
    function NewLines: TArray<string>;
  end;

implementation

uses
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Atlas.Vcl.Controls.Helpers,
  Atlas.ToolsApi.Windows.DockWindow,
  Atlas.IDE.Debugger.Debug.Contract.EventLog;

const
  cFormMark = 'EVENTLOG';
  cFormDetail = ' form %s (%s): %s;';
  cListDetail = ' list %s (%s)';

function IsList(AControl: TControl): Boolean;
begin
  Result := (AControl is TCustomListBox) or (AControl is TCustomListView);
end;

/// <summary>Erste Liste unter AParent (Tiefensuche); AClasses sammelt die Klassen der Steuerelemente.</summary>
function FirstList(AParent: TWinControl; AClasses: TStringBuilder): TWinControl;
var
  mIndex: Integer;
  mControl: TControl;
begin
  Result := nil;
  for mIndex := 0 to AParent.ControlCount - 1 do
  begin
    mControl := AParent.Controls[mIndex];
    AClasses.Append(' ').Append(mControl.ClassName);
    if IsList(mControl) then
    begin
      Exit(TWinControl(mControl));
    end;
    if mControl is TWinControl then
    begin
      Result := FirstList(TWinControl(mControl), AClasses);
      if Result <> nil then
      begin
        Exit;
      end;
    end;
  end;
end;

{ TAtlasIdeEventLogMirror }

constructor TAtlasIdeEventLogMirror.Create(ADebug: TAtlasDebugContext; AOwner: TComponent);
begin
  inherited Create(AOwner);
  FDebug := ADebug;
end;

destructor TAtlasIdeEventLogMirror.Destroy;
begin
  Follow(nil);
  inherited Destroy;
end;

procedure TAtlasIdeEventLogMirror.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);
  TAtlasControls.ForgetRemoved<TWinControl>(FList, AComponent, Operation);
end;

function TAtlasIdeEventLogMirror.Find(out ADetails: string): TWinControl;
var
  mIndex: Integer;
  mForm: TCustomForm;
  mClasses, mDetails: TStringBuilder;
begin
  Result := nil;
  mDetails := TStringBuilder.Create;
  mClasses := TStringBuilder.Create;
  try
    for mIndex := 0 to Screen.CustomFormCount - 1 do
    begin
      mForm := Screen.CustomForms[mIndex];
      // Eigene Fenster nie mitlesen, auch wenn ihr Name passt (Rückkopplung).
      if TAtlasIdeDockWindow.IsDockForm(mForm) then
      begin
        Continue;
      end;
      if (Pos(cFormMark, UpperCase(mForm.Name)) = 0) and (Pos(cFormMark, UpperCase(mForm.ClassName)) = 0) then
      begin
        Continue;
      end;
      mClasses.Clear;
      Result := FirstList(mForm, mClasses);
      mDetails.AppendFormat(cFormDetail, [mForm.Name, mForm.ClassName, Trim(mClasses.ToString)]);
      if Result <> nil then
      begin
        mDetails.AppendFormat(cListDetail, [Result.Name, Result.ClassName]);
        Break;
      end;
    end;
    ADetails := mDetails.ToString;
  finally
    mClasses.Free;
    mDetails.Free;
  end;
end;

function TAtlasIdeEventLogMirror.LineCount: Integer;
begin
  Result := 0;
  if FList is TCustomListBox then
  begin
    Result := TCustomListBox(FList).Items.Count;
  end
  else if FList is TCustomListView then
  begin
    Result := TCustomListView(FList).Items.Count;
  end;
end;

function TAtlasIdeEventLogMirror.Line(AIndex: Integer): string;
var
  mItem: TListItem;
begin
  Result := '';
  if FList is TCustomListBox then
  begin
    Result := TCustomListBox(FList).Items[AIndex];
  end
  else if FList is TCustomListView then
  begin
    mItem := TCustomListView(FList).Items[AIndex];
    Result := Trim(mItem.Caption + ' ' + string.Join(' ', mItem.SubItems.ToStringArray));
  end;
end;

procedure TAtlasIdeEventLogMirror.Follow(AList: TWinControl);
begin
  if FList <> nil then
  begin
    FList.RemoveFreeNotification(Self);
  end;
  FList := AList;
  if FList <> nil then
  begin
    FList.FreeNotification(Self);
  end;
end;

procedure TAtlasIdeEventLogMirror.Remember(ACount: Integer);
var
  mFirst, mIndex: Integer;
begin
  FRead := ACount;
  mFirst := ACount - cAtlasEventTailLines;
  if mFirst < 0 then
  begin
    mFirst := 0;
  end;
  FTail := nil;
  SetLength(FTail, ACount - mFirst);
  for mIndex := mFirst to ACount - 1 do
  begin
    FTail[mIndex - mFirst] := Line(mIndex);
  end;
end;

procedure TAtlasIdeEventLogMirror.StartSession(const ALog: TProc<string>);
var
  mDetails: string;
begin
  Follow(Find(mDetails));
  Remember(LineCount);
  if not Assigned(ALog) then
  begin
    Exit;
  end;
  if FList = nil then
  begin
    ALog('Event log (#580): IDE window not found, no debug output.' + mDetails);
  end
  else
  begin
    ALog('Event log (#580): reading from' + mDetails);
  end;
end;

function TAtlasIdeEventLogMirror.NewLines: TArray<string>;
var
  mCount, mFirst, mIndex: Integer;
begin
  Result := nil;
  // Verschwindet die Liste mit ihrem Formular (Notification), sucht erst die nächste Sitzung neu.
  if (FList = nil) or not FList.HandleAllocated then
  begin
    Exit;
  end;
  mCount := LineCount;
  mFirst := FDebug.StopLogic.EventLog.EventFirstNew(FRead, FTail, mCount, Line);
  for mIndex := mFirst to mCount - 1 do
  begin
    Result := Result + [Line(mIndex)];
  end;
  if (Length(Result) > 0) or (mCount <> FRead) then
  begin
    Remember(mCount);
  end;
end;

end.
