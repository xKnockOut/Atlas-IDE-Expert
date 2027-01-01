/// <summary>Label und Eingabefeld als Paar (#729) in der IDE.</summary>
/// <remarks>
/// Paar, Grundlinie und Text für neue Labels rechnet TAtlasLabelPairs; die Grundlinie kommt aus der Schrift wie bei
/// „Fast bündige Kanten“ (TAtlasIdeNearAlign.Baseline).
/// - Untermenü „Label und Feld“ im Menü „Anordnen“:
///   „Labels an Feldern ausrichten“: Labels der Auswahl (ohne Auswahl alle)
///   rücken auf die Grundlinie bzw. die Textkante ihres Felds, FocusControl
///   wird gesetzt, wenn es leer ist; fehlt ein „&amp;“, nennt die Meldung einen
///   freien Buchstaben. „Label erzeugen“: je markiertem Feld ohne Label ein
///   TLabel links oder darüber. „Paar lösen“/„Paar verbinden“: markierte
///   Labels folgen ihrem Feld nicht mehr bzw. wieder; gemerkt je Ordner in
///   .atlas-labelpairs.json. „Label rückgängig“: letzte Ausrichtung oder die
///   erzeugten Labels.
/// - Beim Bearbeiten (IDesignNotification.ItemsModified, nach dem laufenden
///   Ereignis): Wird ein Feld verschoben, wandern seine Labels mit
///   (moveTogether); ändert sich seine Höhe, rücken sie auf die neue
///   Grundlinie. Ein abgelegtes oder verschobenes Label neben einem Feld rastet
///   ein (baseline) und bekommt FocusControl (focusControl). Mit gedrückter
///   Alt-Taste geschieht nichts.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.LabelPairs;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Generics.Collections,
  Vcl.Controls,
  DesignIntf,
  Atlas.IDE.Designer.Forms.Contract.NearAlign,
  Atlas.IDE.Designer.Forms.Hosting.Context,
  Atlas.IDE.Designer.Forms.Hosting.Created,
  Atlas.IDE.Designer.Forms.Hosting.ExceptionFile,
  Atlas.IDE.Designer.Forms.Hosting.LifeMark,
  Atlas.IDE.Designer.Forms.Hosting.Renames,
  Atlas.IDE.Designer.Forms.Hosting.Snapshot,
  Atlas.IDE.Designer.Forms.Hosting.Tool;

type
{$SCOPEDENUMS ON}
  TAtlasPairsCommand = (AlignLabels, CreateLabels, Release, Join, Undo);
{$SCOPEDENUMS OFF}

  TAtlasIdeLabelPairs = class(TAtlasIdeDesignerTool)
  private type
    TNotification = class(TInterfacedObject, IDesignNotification)
    private
      FOwner: TAtlasIdeLabelPairs;
    public
      /// <summary>Ohne Wirkung.</summary>
      procedure ItemDeleted(const ADesigner: IDesigner; AItem: TPersistent);
      /// <summary>Ohne Wirkung.</summary>
      procedure ItemInserted(const ADesigner: IDesigner; AItem: TPersistent);
      /// <summary>Werte geändert: an den Besitzer melden.</summary>
      procedure ItemsModified(const ADesigner: IDesigner);
      /// <summary>Anderes Formular gewählt: dessen Lagen merken.</summary>
      procedure SelectionChanged(const ADesigner: IDesigner; const ASelection: IDesignerSelections);
      /// <summary>Ohne Wirkung.</summary>
      procedure DesignerOpened(const ADesigner: IDesigner; AResurrecting: Boolean);
      /// <summary>Ohne Wirkung.</summary>
      procedure DesignerClosed(const ADesigner: IDesigner; AGoingDormant: Boolean);
    end;
  public const
    cFileName = '.atlas-labelpairs.json';
  private
    /// <summary>Endet mit dem Werkzeug; danach tut Eingereihtes nichts mehr.</summary>
    FLife: IAtlasLifeMark;
    FSnapshot: TAtlasDesignerSnapshot;
    /// <summary>Von „Label erzeugen“ angelegte Labels für „Label rückgängig“.</summary>
    FCreated: TAtlasDesignerCreated;
    FNotification: TNotification;
    FNotificationRef: IDesignNotification;
    FRoot: TComponent;
    FBounds: TDictionary<string, TRect>;
    FNames: TAtlasKnownNames;
    FBusy: Boolean;
    FQueued: Boolean;
    /// <summary>Werte geändert: Labels ihren Feldern folgen lassen.</summary>
    procedure Changed;
    /// <summary>Schreibt die gelösten Paare; False mit Meldung, wenn das nicht ging.</summary>
    function SaveReleased(const AReleased: TAtlasExceptionFile): Boolean;
    /// <summary>Umbenannte Steuerelemente behalten ihre gemerkte Lage und ihren Eintrag in AReleased: Sonst gälten sie
    /// als neu abgelegt.</summary>
    procedure TakeRenames(const AForm: string; const AReleased: IAtlasNearExceptions);
    /// <summary>Labels folgen ihren verschobenen Feldern im aktuellen Designer.</summary>
    procedure Follow;
    /// <summary>Merkt die Lagen der Steuerelemente von ARoot.</summary>
    procedure Remember(ARoot: TComponent);
    /// <summary>Rückt die Labels von verschobenen Feldern nach; AReleased: frei gegebene Labels. True, wenn etwas
    /// rückte.</summary>
    function FollowControls(ARoot: TComponent; const AReleased: TArray<string>): Boolean;
    /// <summary>Richtet die markierten Labels an ihren Feldern aus.</summary>
    procedure DoAlign;
    /// <summary>Legt Labels für die markierten Felder an.</summary>
    procedure DoCreate;
    /// <summary>Markiert die Felder der Auswahl; ARelease gibt ihre Labels frei.</summary>
    procedure DoMark(ARelease: Boolean);
    /// <summary>Stellt Lagen und angelegte Labels vor dem letzten Schritt wieder her.</summary>
    procedure DoUndo;
  public
    /// <summary>AOnMessage: Zeile in der Meldungsansicht.</summary>
    constructor Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
    destructor Destroy; override;
    /// <summary>Führt den Befehl ACommand aus.</summary>
    procedure Execute(ACommand: TAtlasPairsCommand);
    /// <summary>Lässt sich der letzte Schritt rückgängig machen?</summary>
    function CanUndo: Boolean;
    /// <summary>Gibt es in der Auswahl ein Feld ohne Label?</summary>
    class function CanCreate(AContext: TAtlasDesignerContext): Boolean; static;
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.TypInfo,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  ToolsAPI,
  Atlas.IDE.Designer.Forms.Contract,
  Atlas.IDE.Designer.Forms.Contract.LabelPairs,
  Atlas.IDE.Designer.Forms.Hosting.Settings,
  Atlas.IDE.Designer.Forms.Hosting.Texts,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.IDE.Designer.Forms.Hosting.NearAlign;

function IsLabel(AControl: TControl): Boolean;
begin
  Result := (AControl is TCustomLabel) or (AControl is TCustomStaticText);
end;

function IsField(AControl: TControl): Boolean;
begin
  Result := (AControl is TCustomEdit) or (AControl is TCustomComboBox) or (AControl is TCustomListBox) or
    (AControl is TCommonCalendar);
end;

function FocusOf(ALabel: TControl): TObject;
begin
  Result := nil;
  if IsPublishedProp(ALabel, 'FocusControl') and (PropType(ALabel, 'FocusControl') = tkClass) then
  begin
    Result := GetObjectProp(ALabel, 'FocusControl');
  end;
end;

/// <summary>Felder im selben Parent wie AControl, die ARoot gehören.</summary>
function FieldsBeside(AControl: TControl; ARoot: TComponent): TArray<TControl>;
var
  mIndex: Integer;
  mOther: TControl;
begin
  Result := nil;
  if AControl.Parent = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to AControl.Parent.ControlCount - 1 do
  begin
    mOther := AControl.Parent.Controls[mIndex];
    if (mOther.Owner = ARoot) and IsField(mOther) then
    begin
      Result := Result + [mOther];
    end;
  end;
end;

/// <summary>Feld zu ALabel nach Lage; nil ohne. ASide: links oder darüber.</summary>
function PartnerOf(AContext: TAtlasDesignerContext; ALabel: TControl; ARoot: TComponent; ADistance: Integer;
  out ASide: TAtlasPairSide): TControl;
var
  mFields: TArray<TControl>;
  mRects: TArray<TRect>;
  mField: TControl;
  mMatch: TAtlasPairMatch;
begin
  Result := nil;
  ASide := TAtlasPairSide.None;
  mFields := FieldsBeside(ALabel, ARoot);
  mRects := nil;
  for mField in mFields do
  begin
    mRects := mRects + [mField.BoundsRect];
  end;
  mMatch := AContext.Tool.LabelPairs.FindField(ALabel.BoundsRect, mRects, ADistance);
  if mMatch.Field >= 0 then
  begin
    Result := mFields[mMatch.Field];
    ASide := mMatch.Side;
  end;
end;

/// <summary>Label an sein Feld rücken und FocusControl setzen; True bei Änderung.</summary>
function Snap(AContext: TAtlasDesignerContext; ALabel, AField: TControl; ASide: TAtlasPairSide;
  const ASettings: TAtlasDesignerValues; ACanvas: TCanvas): Boolean;
var
  mAscent, mBaseline: Integer;
  mPoint: TPoint;
begin
  Result := False;
  if ASettings.DesignerLabelPairsFocusControl and (FocusOf(ALabel) = nil) and
    IsPublishedProp(ALabel, 'FocusControl') and (AField is TWinControl) then
  begin
    SetObjectProp(ALabel, 'FocusControl', AField);
    Result := True;
  end;
  if not ASettings.DesignerLabelPairsBaseline then
  begin
    Exit;
  end;
  // Grundlinien nur links neben dem Feld: Darüber zählt die Textkante.
  mAscent := -1;
  mBaseline := -1;
  if ASide <> TAtlasPairSide.Above then
  begin
    mAscent := TAtlasIdeNearAlign.Baseline(ALabel, ACanvas) - ALabel.Top;
    mBaseline := TAtlasIdeNearAlign.Baseline(AField, ACanvas);
  end;
  mPoint := AContext.Tool.LabelPairs.Snapped(ALabel.BoundsRect, AField.BoundsRect, ASide, mAscent, mBaseline);
  if mPoint.X <> ALabel.Left then
  begin
    ALabel.Left := mPoint.X;
    Result := True;
  end;
  if mPoint.Y <> ALabel.Top then
  begin
    ALabel.Top := mPoint.Y;
    Result := True;
  end;
end;

/// <summary>Tastenkürzel der Captions im Parent von AControl, als Großbuchstaben.</summary>
function UsedKeys(AContext: TAtlasDesignerContext; AControl: TControl): string;
var
  mIndex: Integer;
  mText: string;
begin
  Result := '';
  for mIndex := 0 to AControl.Parent.ControlCount - 1 do
  begin
    if TAtlasDesignerAccess.PropText(AControl.Parent.Controls[mIndex], 'Caption', mText) then
    begin
      Result := Result + AContext.Tool.LabelPairs.AcceleratorOf(mText);
    end;
  end;
end;

function ReleasedPath(const AFileName: string): string;
begin
  Result := TPath.Combine(ExtractFilePath(AFileName), TAtlasIdeLabelPairs.cFileName);
end;

/// <summary>Gelöste Paare (Namen der Labels) je Formulardatei; leer ohne lesbare Datei.</summary>
function LoadReleased(AContext: TAtlasDesignerContext; const AFileName: string): TAtlasExceptionFile;
begin
  Result := TAtlasExceptionFile.Open(ReleasedPath(AFileName),
    TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerPairsKind), AContext.Tool.NearExceptionStores.New);
end;

{ TAtlasIdeLabelPairs.TNotification }

procedure TAtlasIdeLabelPairs.TNotification.ItemDeleted(const ADesigner: IDesigner; AItem: TPersistent);
begin
end;

procedure TAtlasIdeLabelPairs.TNotification.ItemInserted(const ADesigner: IDesigner; AItem: TPersistent);
begin
end;

procedure TAtlasIdeLabelPairs.TNotification.ItemsModified(const ADesigner: IDesigner);
begin
  if FOwner <> nil then
  begin
    FOwner.Changed;
  end;
end;

procedure TAtlasIdeLabelPairs.TNotification.SelectionChanged(const ADesigner: IDesigner;
  const ASelection: IDesignerSelections);
begin
  // Vor dem ersten Ziehen den Stand des Formulars kennen.
  if (FOwner <> nil) and not FOwner.FBusy and (ADesigner <> nil) and (ADesigner.Root <> FOwner.FRoot) then
  begin
    FOwner.Remember(ADesigner.Root);
  end;
end;

procedure TAtlasIdeLabelPairs.TNotification.DesignerOpened(const ADesigner: IDesigner; AResurrecting: Boolean);
begin
end;

procedure TAtlasIdeLabelPairs.TNotification.DesignerClosed(const ADesigner: IDesigner; AGoingDormant: Boolean);
begin
end;

{ TAtlasIdeLabelPairs }

constructor TAtlasIdeLabelPairs.Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
begin
  inherited Create(AContext, AOnMessage);
  FLife := TAtlasLifeMark.Create;
  FSnapshot := TAtlasDesignerSnapshot.Create(nil);
  FCreated := TAtlasDesignerCreated.Create(nil);
  FBounds := TDictionary<string, TRect>.Create;
  FNotification := TNotification.Create;
  FNotification.FOwner := Self;
  FNotificationRef := FNotification;
  RegisterDesignNotification(FNotificationRef);
end;

destructor TAtlasIdeLabelPairs.Destroy;
begin
  if FLife <> nil then
  begin
    FLife.Finish;
  end;
  if FNotification <> nil then
  begin
    FNotification.FOwner := nil;
    UnregisterDesignNotification(FNotificationRef);
    FNotificationRef := nil;
  end;
  FBounds.Free;
  FCreated.Free;
  FSnapshot.Free;
  inherited Destroy;
end;

procedure TAtlasIdeLabelPairs.Changed;
begin
  if not TAtlasDesignerSettings.Current.DesignerLabelPairs then
  begin
    FRoot := nil;
    Exit;
  end;
  if FBusy or FQueued then
  begin
    Exit;
  end;
  // Erst nach dem laufenden Ereignis: Dann stehen Lage und Größe fest.
  FQueued := True;
  TAtlasLifeMark.Later(FLife,
    procedure
    begin
      FQueued := False;
      Follow;
    end);
end;

function TAtlasIdeLabelPairs.SaveReleased(const AReleased: TAtlasExceptionFile): Boolean;
var
  mReason: string;
begin
  Result := AReleased.Save(mReason);
  if not Result then
  begin
    Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerPairsSaveFailed, [mReason]));
  end;
end;

procedure TAtlasIdeLabelPairs.TakeRenames(const AForm: string; const AReleased: IAtlasNearExceptions);
var
  mRename: TAtlasRename;
  mBounds: TRect;
begin
  for mRename in FNames.Renamed(FRoot) do
  begin
    AReleased.RenameName(AForm, mRename.OldName, mRename.NewName);
    if FBounds.TryGetValue(mRename.OldName, mBounds) then
    begin
      FBounds.Remove(mRename.OldName);
      FBounds.AddOrSetValue(mRename.NewName, mBounds);
    end;
  end;
end;

procedure TAtlasIdeLabelPairs.Follow;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mReleased: TAtlasExceptionFile;
begin
  if not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Remember(nil);
    Exit;
  end;
  if mRoot = FRoot then
  begin
    mReleased := LoadReleased(Context, mEditor.FileName);
    TakeRenames(ExtractFileName(mEditor.FileName), mReleased.Items);
    SaveReleased(mReleased);
  end;
  // Alt beim Ziehen löst das Paar für diesen Vorgang.
  if (mRoot = FRoot) and (GetKeyState(VK_MENU) >= 0) and
    FollowControls(mRoot, mReleased.Items.Keys(ExtractFileName(mEditor.FileName))) and
    (TAtlasDesignerAccess.DesignerOf(mEditor) <> nil) then
  begin
    FBusy := True;
    try
      TAtlasDesignerAccess.DesignerOf(mEditor).Modified;
    finally
      FBusy := False;
    end;
  end;
  Remember(mRoot);
end;

procedure TAtlasIdeLabelPairs.Remember(ARoot: TComponent);
var
  mIndex: Integer;
begin
  FRoot := ARoot;
  FNames := TAtlasKnownNames.Take(ARoot);
  FBounds.Clear;
  if ARoot = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to ARoot.ComponentCount - 1 do
  begin
    if ARoot.Components[mIndex] is TControl then
    begin
      FBounds.AddOrSetValue(ARoot.Components[mIndex].Name, TControl(ARoot.Components[mIndex]).BoundsRect);
    end;
  end;
end;

/// <summary>Labels von AField nach dem alten Stand (FocusControl oder Lage).</summary>
function LabelsOf(AContext: TAtlasDesignerContext; AField: TControl; ARoot: TComponent;
  const AOld: TDictionary<string, TRect>; ADistance: Integer): TArray<TControl>;
var
  mIndex: Integer;
  mControl: TControl;
  mOldLabel, mOldField: TRect;
begin
  Result := nil;
  if (AField.Parent = nil) or not AOld.TryGetValue(AField.Name, mOldField) then
  begin
    Exit;
  end;
  for mIndex := 0 to AField.Parent.ControlCount - 1 do
  begin
    mControl := AField.Parent.Controls[mIndex];
    if (mControl.Owner = ARoot) and IsLabel(mControl) and AOld.TryGetValue(mControl.Name, mOldLabel) and
      ((FocusOf(mControl) = AField) or (AContext.Tool.LabelPairs.FindField(mOldLabel, [mOldField],
      ADistance).Field = 0)) then
    begin
      Result := Result + [mControl];
    end;
  end;
end;

/// <summary>Vom Benutzer geänderte Steuerelemente (neu oder mit anderer Lage).</summary>
function Moved(ARoot: TComponent; const AOld: TDictionary<string, TRect>): TArray<TControl>;
var
  mIndex: Integer;
  mControl: TControl;
  mOld: TRect;
begin
  Result := nil;
  for mIndex := 0 to ARoot.ComponentCount - 1 do
  begin
    if not (ARoot.Components[mIndex] is TControl) then
    begin
      Continue;
    end;
    mControl := TControl(ARoot.Components[mIndex]);
    if (mControl.Parent <> nil) and (not AOld.TryGetValue(mControl.Name, mOld) or (mOld <> mControl.BoundsRect)) then
    begin
      Result := Result + [mControl];
    end;
  end;
end;

type
  /// <summary>Was beim Mitnehmen für jedes verschobene Steuerelement gleich ist.</summary>
  TFollowRun = record
    Root: TComponent;
    /// <summary>Lagen vor dem Verschieben.</summary>
    Old: TDictionary<string, TRect>;
    Moved: TArray<TControl>;
    /// <summary>Namen der gelösten Labels.</summary>
    Released: TArray<string>;
    /// <summary>Zeichenfläche zum Messen.</summary>
    Canvas: TCanvas;
  end;

/// <summary>Labels eines verschobenen Felds mitnehmen; True bei Änderung.</summary>
function FollowField(AContext: TAtlasDesignerContext; AField: TControl; const ARun: TFollowRun): Boolean;
var
  mSettings: TAtlasDesignerValues;
  mOld: TRect;
  mPoint: TPoint;
  mLabel, mOther: TControl;
  mSide: TAtlasPairSide;
  mTogether: Boolean;
begin
  Result := False;
  mSettings := TAtlasDesignerSettings.Current;
  if not ARun.Old.TryGetValue(AField.Name, mOld) then
  begin
    Exit;
  end;
  for mLabel in LabelsOf(AContext, AField, ARun.Root, ARun.Old, mSettings.DesignerLabelPairsPairDistance) do
  begin
    mTogether := False;
    for mOther in ARun.Moved do
    begin
      mTogether := mTogether or (mOther = mLabel);
    end;
    if mTogether or AContext.Model.DesignerNames.Contains(ARun.Released, mLabel.Name) or
      not mSettings.DesignerLabelPairsMoveTogether then
    begin
      Continue;
    end;
    mPoint := AContext.Tool.LabelPairs.Follow(mLabel.BoundsRect, mOld, AField.BoundsRect);
    mLabel.SetBounds(mPoint.X, mPoint.Y, mLabel.Width, mLabel.Height);
    Result := True;
    if (AField.Height <> mOld.Height) and (PartnerOf(AContext, mLabel, ARun.Root,
      mSettings.DesignerLabelPairsPairDistance, mSide) = AField) then
    begin
      Snap(AContext, mLabel, AField, mSide, mSettings, ARun.Canvas);
    end;
  end;
end;

/// <summary>Abgelegtes oder verschobenes Label an seinem Feld einrasten; True bei Änderung.</summary>
function FollowLabel(AContext: TAtlasDesignerContext; ALabel: TControl; const ARun: TFollowRun): Boolean;
var
  mSettings: TAtlasDesignerValues;
  mField: TControl;
  mSide: TAtlasPairSide;
begin
  Result := False;
  mSettings := TAtlasDesignerSettings.Current;
  if AContext.Model.DesignerNames.Contains(ARun.Released, ALabel.Name) then
  begin
    Exit;
  end;
  mField := PartnerOf(AContext, ALabel, ARun.Root, mSettings.DesignerLabelPairsPairDistance, mSide);
  if mField <> nil then
  begin
    Result := Snap(AContext, ALabel, mField, mSide, mSettings, ARun.Canvas);
  end;
end;

function TAtlasIdeLabelPairs.FollowControls(ARoot: TComponent; const AReleased: TArray<string>): Boolean;
var
  mRun: TFollowRun;
  mControl: TControl;
  mBitmap: TBitmap;
begin
  Result := False;
  mRun.Moved := Moved(ARoot, FBounds);
  if Length(mRun.Moved) = 0 then
  begin
    Exit;
  end;
  mRun.Root := ARoot;
  mRun.Old := FBounds;
  mRun.Released := AReleased;
  mBitmap := TBitmap.Create;
  try
    mRun.Canvas := mBitmap.Canvas;
    for mControl in mRun.Moved do
    begin
      if IsField(mControl) then
      begin
        Result := FollowField(Context, mControl, mRun) or Result;
      end
      else if IsLabel(mControl) then
      begin
        Result := FollowLabel(Context, mControl, mRun) or Result;
      end;
    end;
  finally
    mBitmap.Free;
  end;
end;

/// <summary>Labels der Auswahl oder der markierten Felder; ohne Auswahl alle des Formulars.</summary>
function TargetLabels(ARoot: TComponent; const ASelected: TArray<TComponent>): TArray<TControl>;
var
  mIndex: Integer;
  mControl: TControl;
  mItem: TComponent;
  mTaken: Boolean;
begin
  Result := nil;
  for mIndex := 0 to ARoot.ComponentCount - 1 do
  begin
    if not (ARoot.Components[mIndex] is TControl) or not IsLabel(TControl(ARoot.Components[mIndex])) then
    begin
      Continue;
    end;
    mControl := TControl(ARoot.Components[mIndex]);
    mTaken := Length(ASelected) = 0;
    for mItem in ASelected do
    begin
      mTaken := mTaken or (mItem = mControl) or (mItem = FocusOf(mControl));
    end;
    if mTaken and (mControl.Parent <> nil) then
    begin
      Result := Result + [mControl];
    end;
  end;
end;

procedure TAtlasIdeLabelPairs.DoAlign;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mSettings: TAtlasDesignerValues;
  mLabel, mField: TControl;
  mSide: TAtlasPairSide;
  mBitmap: TBitmap;
  mCount: Integer;
  mText, mSuggestion: string;
begin
  if not TAtlasDesignerAccess.Current(mEditor, mRoot) or (TAtlasDesignerAccess.DesignerOf(mEditor) = nil) then
  begin
    Exit;
  end;
  mSettings := TAtlasDesignerSettings.Current;
  FSnapshot.Take(mRoot);
  FCreated.Clear;
  mCount := 0;
  mBitmap := TBitmap.Create;
  FBusy := True;
  try
    for mLabel in TargetLabels(mRoot, TAtlasDesignerAccess.Selection(mEditor, mRoot)) do
    begin
      mField := PartnerOf(Context, mLabel, mRoot, mSettings.DesignerLabelPairsPairDistance, mSide);
      if (mField <> nil) and Snap(Context, mLabel, mField, mSide, mSettings, mBitmap.Canvas) then
      begin
        Inc(mCount);
      end;
      if (mField <> nil) and TAtlasDesignerAccess.PropText(mLabel, 'Caption', mText) then
      begin
        mSuggestion := Context.Tool.LabelPairs.FreeAccelerator(mText, UsedKeys(Context, mLabel));
        if mSuggestion <> '' then
        begin
          Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerPairsAccelerator, [mLabel.Name, mSuggestion]));
        end;
      end;
    end;
    TAtlasDesignerAccess.DesignerOf(mEditor).Modified;
  finally
    FSnapshot.Keep;
    FBusy := False;
    mBitmap.Free;
  end;
  Remember(mRoot);
  Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerPairsAligned, [mCount]));
end;

/// <summary>Markierte Felder ohne Label (weder FocusControl noch Lage).</summary>
function Unlabeled(AContext: TAtlasDesignerContext; ARoot: TComponent; const ASelected: TArray<TComponent>;
  ADistance: Integer): TArray<TControl>;
var
  mItem: TComponent;
  mIndex: Integer;
  mSide: TAtlasPairSide;
  mHas: Boolean;
  mControl: TControl;
begin
  Result := nil;
  for mItem in ASelected do
  begin
    if not (mItem is TControl) or not IsField(TControl(mItem)) or (TControl(mItem).Parent = nil) then
    begin
      Continue;
    end;
    mHas := False;
    for mIndex := 0 to ARoot.ComponentCount - 1 do
    begin
      if (ARoot.Components[mIndex] is TControl) and IsLabel(TControl(ARoot.Components[mIndex])) then
      begin
        mControl := TControl(ARoot.Components[mIndex]);
        mHas := mHas or (FocusOf(mControl) = mItem) or ((mControl.Parent = TControl(mItem).Parent) and
          (PartnerOf(AContext, mControl, ARoot, ADistance, mSide) = mItem));
      end;
    end;
    if not mHas then
    begin
      Result := Result + [TControl(mItem)];
    end;
  end;
end;

function UniqueName(ARoot: TComponent; const AName: string): string;
var
  mNumber: Integer;
begin
  Result := AName;
  mNumber := 1;
  while ARoot.FindComponent(Result) <> nil do
  begin
    Inc(mNumber);
    Result := AName + IntToStr(mNumber);
  end;
end;

/// <summary>Neues Label für AField anlegen, beschriften und an seinen Platz rücken.</summary>
function NewLabel(AContext: TAtlasDesignerContext; const ASurface: IAtlasDesignSurface; ARoot: TComponent;
  AField: TControl; const ASettings: TAtlasDesignerValues; ACanvas: TCanvas): TControl;
var
  mSide: TAtlasPairSide;
  mPoint: TPoint;
  mAscent, mGap: Integer;
begin
  Result := TControl(ASurface.CreateComponent(TLabel, AField.Parent));
  Result.SetBounds(AField.Left, AField.Top, Result.Width, Result.Height);
  Result.Name := UniqueName(ARoot, AContext.Tool.LabelPairs.NameFor(AField.Name));
  TLabel(Result).Caption := AContext.Tool.LabelPairs.CaptionFor(AField.Name, ASettings.DesignerLabelPairsAbbreviations);
  if AField is TWinControl then
  begin
    TLabel(Result).FocusControl := TWinControl(AField);
  end;
  mSide := AContext.Tool.LabelPairs.NewSide(SameText(ASettings.DesignerLabelPairsNewLabelPosition,
    TAtlasDesignerSettings.cLabelAbove));
  mAscent := TAtlasIdeNearAlign.Baseline(Result, ACanvas) - Result.Top;
  mGap := AContext.Tool.LabelPairs.GapOf(mSide);
  mPoint := AContext.Tool.LabelPairs.Place(AField.BoundsRect, TSize.Create(Result.Width, Result.Height), mSide, mGap,
    TAtlasIdeNearAlign.Baseline(AField, ACanvas), mAscent);
  Result.SetBounds(mPoint.X, mPoint.Y, Result.Width, Result.Height);
end;

procedure TAtlasIdeLabelPairs.DoCreate;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mSurface: IAtlasDesignSurface;
  mSettings: TAtlasDesignerValues;
  mField: TControl;
  mBitmap: TBitmap;
begin
  if not TAtlasDesignerAccess.Current(mEditor, mRoot) or (TAtlasDesignerAccess.DesignerOf(mEditor) = nil) then
  begin
    Exit;
  end;
  mSurface := Context.Surfaces.Make(TAtlasDesignerAccess.DesignerOf(mEditor), mEditor);
  mSettings := TAtlasDesignerSettings.Current;
  FSnapshot.Take(mRoot);
  FCreated.Clear;
  mBitmap := TBitmap.Create;
  FBusy := True;
  try
    for mField in Unlabeled(Context, mRoot, TAtlasDesignerAccess.Selection(mEditor, mRoot),
      mSettings.DesignerLabelPairsPairDistance) do
    begin
      FCreated.Add(NewLabel(Context, mSurface, mRoot, mField, mSettings, mBitmap.Canvas));
    end;
    mSurface.Modified;
  finally
    FSnapshot.Keep;
    FBusy := False;
    mBitmap.Free;
  end;
  Remember(mRoot);
  Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerPairsCreated, [FCreated.Count]));
end;

procedure TAtlasIdeLabelPairs.DoMark(ARelease: Boolean);
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mReleased: TAtlasExceptionFile;
  mNames: TArray<string>;
  mLabel: TControl;
begin
  if not TAtlasDesignerAccess.Current(mEditor, mRoot) or
    (Length(TAtlasDesignerAccess.Selection(mEditor, mRoot)) = 0) then
  begin
    Exit;
  end;
  mNames := nil;
  for mLabel in TargetLabels(mRoot, TAtlasDesignerAccess.Selection(mEditor, mRoot)) do
  begin
    mNames := mNames + [mLabel.Name];
  end;
  mReleased := LoadReleased(Context, mEditor.FileName);
  if ARelease then
  begin
    mReleased.Items.Add(ExtractFileName(mEditor.FileName), mNames);
  end
  else
  begin
    mReleased.Items.RemoveNames(ExtractFileName(mEditor.FileName), mNames);
  end;
  if SaveReleased(mReleased) then
  begin
    Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerPairsMarked, [Length(mNames)]));
  end;
end;

procedure TAtlasIdeLabelPairs.DoUndo;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mSurface: IAtlasDesignSurface;
  mUndone: string;
begin
  if not CanUndo or not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Exit;
  end;
  FBusy := True;
  try
    // Erst die erzeugten Labels löschen (nur die noch lebenden dieses Formulars), dann die Lage der übrigen
    // zurücksetzen.
    mSurface := Context.Surfaces.Wrap(TAtlasDesignerAccess.DesignerOf(mEditor));
    if (mSurface <> nil) and (FCreated.Undo(mSurface) > 0) then
    begin
      mSurface.Modified;
    end;
    mUndone := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerPairsUndone);
    if not UndoBounds(FSnapshot, mUndone) then
    begin
      Say(mUndone);
    end;
  finally
    FBusy := False;
  end;
  Remember(mRoot);
end;

procedure TAtlasIdeLabelPairs.Execute(ACommand: TAtlasPairsCommand);
begin
  if not TAtlasDesignerSettings.Current.DesignerLabelPairs then
  begin
    Exit;
  end;
  case ACommand of
    TAtlasPairsCommand.AlignLabels:
      DoAlign;
    TAtlasPairsCommand.CreateLabels:
      DoCreate;
    TAtlasPairsCommand.Release:
      DoMark(True);
    TAtlasPairsCommand.Join:
      DoMark(False);
    TAtlasPairsCommand.Undo:
      DoUndo;
  end;
end;

function TAtlasIdeLabelPairs.CanUndo: Boolean;
begin
  Result := FSnapshot.CanRestore(Context.Surfaces.Active) or FCreated.Holds(Context.Surfaces.Active);
end;

class function TAtlasIdeLabelPairs.CanCreate(AContext: TAtlasDesignerContext): Boolean;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
begin
  Result := TAtlasDesignerAccess.Current(mEditor, mRoot) and (Length(Unlabeled(AContext, mRoot,
    TAtlasDesignerAccess.Selection(mEditor, mRoot),
    TAtlasDesignerSettings.Current.DesignerLabelPairsPairDistance)) > 0);
end;

end.
