/// <summary>Stand von Lage und Größe im Designer für „… rückgängig“ der Befehle im Menü „Anordnen“.</summary>
/// <remarks>
/// Stand von Lage und Größe im Designer für „… rückgängig“ der Befehle im Menü
/// „Anordnen“ und der Werkzeuge mit Griffen, die nur Lage und Größe ändern
/// (#740, #742), ohne Open Tools API über IAtlasDesignSurface. Ablauf: Take
/// vor dem Befehl, Keep danach, Restore für „rückgängig“.
/// - Keep behält nur, was der Befehl geändert hat, je Steuerelement mit Lage
///   davor und danach und dem Parent, dazu den Client des Formulars.
/// - Restore setzt nur zurück, was noch auf „danach“ steht und denselben
///   Parent hat. Was seitdem jemand angefasst hat, bleibt (Skipped, #4376).
/// - Gemerkt sind die Komponenten selbst, nicht ihre Namen (wie
///   TAtlasDesignerCreated): Umbenennen stört nicht, gelöschte Steuerelemente
///   und geschlossene Formulare fallen über FreeNotification heraus.
/// - Zurück geht es Ebene für Ebene, Eltern vor Kindern: Ein Parent, der nach
///   seinen Kindern an die Reihe kommt, zöge verankerte Kinder wieder mit.
/// - Alle anderen Steuerelemente ohne Align bleiben, wo sie sind, auch wenn
///   ihr Anker sie mit dem zurückgesetzten Parent mitziehen würde.
/// - Lagen gelten ohne Bildlauf des Parents.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.Snapshot;

interface

uses
  System.Classes,
  System.Types,
  Vcl.Controls,
  Atlas.IDE.Designer.Forms.Contract;

type
  TAtlasDesignerSnapshot = class(TComponent)
  private type
    /// <summary>Ein Steuerelement mit seiner Lage vor und nach dem Befehl.</summary>
    TItem = record
      Control: TControl;
      Parent: TWinControl;
      Before: TRect;
      After: TRect;
      /// <summary>Steht das Steuerelement noch dort, wo der Befehl es hingesetzt hat?</summary>
      function Untouched: Boolean;
    end;

    /// <summary>Lage, die ein Steuerelement nach dem Zurücksetzen haben soll.</summary>
    TTarget = record
      Control: TControl;
      Place: TRect;
      Level: Integer;
    end;
  private
    FRoot: TComponent;
    FItems: TArray<TItem>;
    FClientBefore: TPoint;
    FClientAfter: TPoint;
    FKept: Boolean;
    FSkipped: Integer;
    /// <summary>Merkt AComponent und lässt sich ihre Freigabe melden.</summary>
    procedure Watch(AComponent: TComponent);
    /// <summary>Alles vergessen und bei den Komponenten abmelden.</summary>
    procedure Clear;
    /// <summary>Hat der Befehl den Client des Formulars geändert?</summary>
    function ClientChanged: Boolean;
    /// <summary>Lässt sich der Client des Formulars zurücksetzen (geändert und noch auf „danach“)?</summary>
    function ClientUntouched: Boolean;
    /// <summary>Soll AControl vor den Befehl zurück? APlace: seine Lage davor.</summary>
    function GoesBack(AControl: TControl; out APlace: TRect): Boolean;
    /// <summary>Ziellagen aller Steuerelemente, Eltern vor Kindern (nach Ebenen); ohne ausgerichtete, die der Befehl
    /// nicht geändert hat.</summary>
    function Targets: TArray<TTarget>;
  protected
    /// <summary>Freigegebene Steuerelemente fallen heraus; mit dem Formular ist der ganze Stand weg.</summary>
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
  public
    destructor Destroy; override;
    /// <summary>Vor dem Befehl: Lage aller Steuerelemente des Formulars ARoot merken.</summary>
    procedure Take(ARoot: TComponent);
    /// <summary>Nach dem Befehl: nur behalten, was er geändert hat.</summary>
    procedure Keep;
    /// <summary>Gilt der Stand für das Formular von ASurface?</summary>
    function Matches(const ASurface: IAtlasDesignSurface): Boolean;
    /// <summary>Gibt es im Formular von ASurface etwas zurückzusetzen?</summary>
    function CanRestore(const ASurface: IAtlasDesignSurface): Boolean;
    /// <summary>Stand wiederherstellen und dem Designer melden; danach ist er verbraucht. False, wenn es nichts
    /// zurückzusetzen gibt.</summary>
    function Restore(const ASurface: IAtlasDesignSurface): Boolean;
    /// <summary>Zahl der vom Befehl geänderten Steuerelemente (und Formulargrößen), die das letzte Restore stehen
    /// ließ, weil sie seitdem geändert wurden.</summary>
    property Skipped: Integer read FSkipped;
  end;

implementation

uses
  Vcl.Forms;

/// <summary>Bildlauf von AParent; (0, 0) ohne Bildlaufleisten.</summary>
function ScrollOf(AParent: TWinControl): TPoint;
begin
  Result := Point(0, 0);
  if AParent is TScrollingWinControl then
  begin
    Result := Point(TScrollingWinControl(AParent).HorzScrollBar.Position,
      TScrollingWinControl(AParent).VertScrollBar.Position);
  end;
end;

/// <summary>Lage von AControl in seinem Parent ohne dessen Bildlauf.</summary>
function PlaceOf(AControl: TControl): TRect;
begin
  Result := AControl.BoundsRect;
  Result.Offset(ScrollOf(AControl.Parent));
end;

/// <summary>AControl an die Lage APlace (ohne Bildlauf) setzen; False, wenn es schon dort steht.</summary>
function PutTo(AControl: TControl; const APlace: TRect): Boolean;
var
  mBounds: TRect;
begin
  Result := PlaceOf(AControl) <> APlace;
  if Result then
  begin
    mBounds := APlace;
    mBounds.Offset(-ScrollOf(AControl.Parent).X, -ScrollOf(AControl.Parent).Y);
    AControl.BoundsRect := mBounds;
  end;
end;

/// <summary>Zahl der Elternelemente über AControl.</summary>
function LevelOf(AControl: TControl): Integer;
var
  mParent: TWinControl;
begin
  Result := 0;
  mParent := AControl.Parent;
  while mParent <> nil do
  begin
    Inc(Result);
    mParent := mParent.Parent;
  end;
end;

/// <summary>Client von ARoot; (0, 0), wenn es kein Steuerelement ist (Datenmodul).</summary>
function ClientOf(ARoot: TComponent): TPoint;
begin
  Result := Point(0, 0);
  if ARoot is TControl then
  begin
    Result := Point(TControl(ARoot).ClientWidth, TControl(ARoot).ClientHeight);
  end;
end;

{ TAtlasDesignerSnapshot.TItem }

function TAtlasDesignerSnapshot.TItem.Untouched: Boolean;
begin
  Result := (Control.Parent = Parent) and (PlaceOf(Control) = After);
end;

{ TAtlasDesignerSnapshot }

destructor TAtlasDesignerSnapshot.Destroy;
begin
  Clear;
  inherited Destroy;
end;

procedure TAtlasDesignerSnapshot.Notification(AComponent: TComponent; AOperation: TOperation);
var
  mIndex, mCount: Integer;
begin
  inherited Notification(AComponent, AOperation);
  if AOperation <> opRemove then
  begin
    Exit;
  end;
  if AComponent = FRoot then
  begin
    FRoot := nil;
    FKept := False;
  end;
  mCount := 0;
  for mIndex := 0 to High(FItems) do
  begin
    if FItems[mIndex].Control <> AComponent then
    begin
      FItems[mCount] := FItems[mIndex];
      Inc(mCount);
    end;
  end;
  SetLength(FItems, mCount);
end;

procedure TAtlasDesignerSnapshot.Watch(AComponent: TComponent);
begin
  AComponent.FreeNotification(Self);
end;

procedure TAtlasDesignerSnapshot.Clear;
var
  mItem: TItem;
begin
  for mItem in FItems do
  begin
    mItem.Control.RemoveFreeNotification(Self);
  end;
  FItems := nil;
  if FRoot <> nil then
  begin
    FRoot.RemoveFreeNotification(Self);
  end;
  FRoot := nil;
  FKept := False;
end;

procedure TAtlasDesignerSnapshot.Take(ARoot: TComponent);
var
  mIndex, mCount: Integer;
  mControl: TControl;
begin
  Clear;
  FSkipped := 0;
  FRoot := ARoot;
  Watch(ARoot);
  FClientBefore := ClientOf(ARoot);
  FClientAfter := FClientBefore;
  SetLength(FItems, ARoot.ComponentCount);
  mCount := 0;
  for mIndex := 0 to ARoot.ComponentCount - 1 do
  begin
    if ARoot.Components[mIndex] is TControl then
    begin
      mControl := TControl(ARoot.Components[mIndex]);
      FItems[mCount].Control := mControl;
      FItems[mCount].Parent := mControl.Parent;
      FItems[mCount].Before := PlaceOf(mControl);
      Inc(mCount);
    end;
  end;
  SetLength(FItems, mCount);
  for mIndex := 0 to High(FItems) do
  begin
    Watch(FItems[mIndex].Control);
  end;
end;

procedure TAtlasDesignerSnapshot.Keep;
var
  mIndex, mCount: Integer;
  mItem: TItem;
begin
  if FRoot = nil then
  begin
    Exit;
  end;
  FClientAfter := ClientOf(FRoot);
  mCount := 0;
  for mIndex := 0 to High(FItems) do
  begin
    mItem := FItems[mIndex];
    mItem.After := PlaceOf(mItem.Control);
    if (mItem.Control.Parent = mItem.Parent) and (mItem.After <> mItem.Before) then
    begin
      FItems[mCount] := mItem;
      Inc(mCount);
    end
    else
    begin
      mItem.Control.RemoveFreeNotification(Self);
    end;
  end;
  SetLength(FItems, mCount);
  FKept := True;
end;

function TAtlasDesignerSnapshot.ClientChanged: Boolean;
begin
  Result := FClientBefore <> FClientAfter;
end;

function TAtlasDesignerSnapshot.ClientUntouched: Boolean;
begin
  Result := ClientChanged and (ClientOf(FRoot) = FClientAfter);
end;

function TAtlasDesignerSnapshot.Matches(const ASurface: IAtlasDesignSurface): Boolean;
begin
  Result := FKept and (ASurface <> nil) and (ASurface.Root = FRoot);
end;

function TAtlasDesignerSnapshot.CanRestore(const ASurface: IAtlasDesignSurface): Boolean;
var
  mItem: TItem;
begin
  Result := False;
  if not Matches(ASurface) then
  begin
    Exit;
  end;
  if ClientUntouched then
  begin
    Exit(True);
  end;
  for mItem in FItems do
  begin
    if mItem.Untouched then
    begin
      Exit(True);
    end;
  end;
end;

function TAtlasDesignerSnapshot.GoesBack(AControl: TControl; out APlace: TRect): Boolean;
var
  mItem: TItem;
begin
  Result := False;
  for mItem in FItems do
  begin
    if mItem.Control = AControl then
    begin
      APlace := mItem.Before;
      Result := mItem.Untouched;
      Break;
    end;
  end;
end;

function TAtlasDesignerSnapshot.Targets: TArray<TTarget>;
var
  mTarget: TTarget;
  mIndex, mPlace: Integer;
  mBack: Boolean;
begin
  FSkipped := Length(FItems);
  Result := nil;
  for mIndex := 0 to FRoot.ComponentCount - 1 do
  begin
    if not (FRoot.Components[mIndex] is TControl) then
    begin
      Continue;
    end;
    mTarget.Control := TControl(FRoot.Components[mIndex]);
    mBack := GoesBack(mTarget.Control, mTarget.Place);
    if mBack then
    begin
      Dec(FSkipped);
    end
    else
    begin
      mTarget.Place := PlaceOf(mTarget.Control);
    end;
    if (mTarget.Control.Parent = nil) or not (mBack or (mTarget.Control.Align = alNone)) then
    begin
      Continue;
    end;
    mTarget.Level := LevelOf(mTarget.Control);
    mPlace := Length(Result);
    while (mPlace > 0) and (Result[mPlace - 1].Level > mTarget.Level) do
    begin
      Dec(mPlace);
    end;
    Insert(mTarget, Result, mPlace);
  end;
end;

function TAtlasDesignerSnapshot.Restore(const ASurface: IAtlasDesignSurface): Boolean;
var
  mTargets: TArray<TTarget>;
  mTarget: TTarget;
  mPass, mLevels: Integer;
  mChanged: Boolean;
begin
  FSkipped := 0;
  Result := CanRestore(ASurface);
  if not Result then
  begin
    if Matches(ASurface) then
    begin
      FSkipped := Length(FItems);
    end;
    Exit;
  end;
  // Vor dem ersten Setzen bestimmen: Jedes gesetzte Elternelement verschiebt verankerte Kinder.
  mTargets := Targets;
  mLevels := 0;
  if Length(mTargets) > 0 then
  begin
    mLevels := mTargets[High(mTargets)].Level + 1;
  end;
  if ClientUntouched then
  begin
    TControl(FRoot).ClientWidth := FClientBefore.X;
    TControl(FRoot).ClientHeight := FClientBefore.Y;
  end
  else if ClientChanged then
  begin
    Inc(FSkipped);
  end;
  // Ein Durchgang nach Ebenen genügt für Anker. Ausgerichtete Geschwister (Align) und AutoSize können ein schon
  // gesetztes Elternelement noch ändern: deshalb nachprüfen, höchstens einmal je Ebene.
  mPass := 0;
  repeat
    mChanged := False;
    for mTarget in mTargets do
    begin
      mChanged := PutTo(mTarget.Control, mTarget.Place) or mChanged;
    end;
    Inc(mPass);
  until not mChanged or (mPass > mLevels);
  Clear;
  ASurface.Modified;
end;

end.
