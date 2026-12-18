/// <summary>Steuerelemente in einen vorhandenen Container umhängen, ohne VCL und Windows.</summary>
/// <remarks>
/// Steuerelemente in einen vorhandenen Container umhängen (#2565), ohne VCL und Windows. Alle Lagen im Client der
/// Wurzel (Formular), das Ergebnis im Client des Ziels.
/// - Ziel: nicht das bisherige Elternelement, nicht eines der umgehängten Steuerelemente und keines ihrer Kinder
///   (ATargetChain: das Ziel und seine Eltern bis zur Wurzel).
/// - Lage: bildschirmgleich, wenn das Ziel das umschließende Rechteck der Auswahl ganz enthält; sonst links oben im
///   Ziel mit AMargin Abstand. Die Steuerelemente behalten ihre Lage zueinander und ragen nie rechts oder unten aus
///   dem Ziel, solange sie hineinpassen (Rechnung wie beim Einpacken, TAtlasContainerWrap).
/// - Anker bleiben. Ragt ein rechts bzw. unten verankertes Steuerelement trotzdem aus dem Ziel (breiter oder höher
///   als das Ziel), meldet der Plan das.
/// - Align: Ein zweites alClient im Ziel meldet der Plan und sperrt das Umhängen (Blocked); alTop usw. reihen sich
///   im Hosting über die neue Lage ein.
/// - TabOrder: Die Kinder des Ziels behalten ihre Reihenfolge; jedes umgehängte kommt vor das erste, vor dem es in
///   Lesereihenfolge steht (TAtlasTabOrder.ReadsBefore). Das Ergebnis ist aufsteigend zu setzen; die Lücke im alten
///   Elternelement schließt die VCL beim Umhängen selbst.</remarks>
unit Atlas.IDE.Designer.Forms.Reparent;

interface

uses
  System.Types,
  Atlas.IDE.Designer.Forms.Contract.Reparent,
  Atlas.IDE.Designer.Forms.Contract.TabOrder;

type
  TAtlasReparent = class
  public
    /// <summary>Darf AMoving nach ATargetChain[0] (ATargetChain: Ziel, dann seine Eltern)?</summary>
    class function CanTarget(const AMoving, ATargetChain: TArray<string>; const ACurrentParent: string): Boolean;
      static;
    /// <summary>Lagen im Client des Ziels: AMoving im Client der Wurzel, ATargetClient = Client des Ziels in der
    /// Wurzel.</summary>
    class function Placement(const AMoving: TArray<TRect>; const ATargetClient: TRect;
      AMargin: Integer): TArray<TRect>; static;
    /// <summary>Neue TabOrder im Ziel, aufsteigend; ABounds und AExisting.Bounds im selben Koordinatensystem.
    /// </summary>
    class function TabOrders(const AMoving: TArray<TAtlasReparentItem>; const ABounds: TArray<TRect>;
      const AExisting: TArray<TAtlasReparentItem>; ARightToLeft: Boolean): TArray<TAtlasTabAssignment>; static;
    /// <summary>Plan für das Umhängen von AMoving in den Client ATargetClient neben AExisting; gesperrt bei zwei
    /// Steuerelementen mit Align Client.</summary>
    class function Plan(const AMoving, AExisting: TArray<TAtlasReparentItem>; const ATargetClient: TRect;
      AMargin: Integer; ARightToLeft: Boolean): TAtlasReparentPlan; static;
  end;

  /// <summary>IAtlasReparent über die Klassenmethoden von TAtlasReparent (für das Hosting).</summary>
  TAtlasReparentService = class(TInterfacedObject, IAtlasReparent)
  public
    /// <inheritdoc/>
    function CanTarget(const AMoving, ATargetChain: TArray<string>; const ACurrentParent: string): Boolean;
    /// <inheritdoc/>
    function Plan(const AMoving, AExisting: TArray<TAtlasReparentItem>; const ATargetClient: TRect;
      AMargin: Integer; ARightToLeft: Boolean): TAtlasReparentPlan;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.IDE.Designer.Forms.Contract.Anchors,
  Atlas.IDE.Designer.Forms.Names,
  Atlas.IDE.Designer.Forms.TabOrder,
  Atlas.IDE.Designer.Forms.Wrap;

{ TAtlasReparent }

class function TAtlasReparent.CanTarget(const AMoving, ATargetChain: TArray<string>;
  const ACurrentParent: string): Boolean;
var
  mName: string;
begin
  Result := (Length(AMoving) > 0) and (Length(ATargetChain) > 0) and not SameText(ATargetChain[0], ACurrentParent);
  for mName in ATargetChain do
  begin
    Result := Result and not TAtlasDesignerNames.Contains(AMoving, mName);
  end;
end;

class function TAtlasReparent.Placement(const AMoving: TArray<TRect>; const ATargetClient: TRect;
  AMargin: Integer): TArray<TRect>;
var
  mEnclosing: TRect;
  mShift: TPoint;
  mIndex: Integer;
begin
  Result := nil;
  if Length(AMoving) = 0 then
  begin
    Exit;
  end;
  mEnclosing := TAtlasContainerWrap.Enclosing(AMoving);
  if not ATargetClient.Contains(mEnclosing) then
  begin
    // Links oben im Ziel, dann so weit zurück, dass rechts und unten nichts übersteht; links und oben gehen vor.
    mShift := Point(ATargetClient.Left + AMargin - mEnclosing.Left, ATargetClient.Top + AMargin - mEnclosing.Top);
    mShift.X := Max(ATargetClient.Left - mEnclosing.Left,
      mShift.X - Max(0, mEnclosing.Right + mShift.X - ATargetClient.Right));
    mShift.Y := Max(ATargetClient.Top - mEnclosing.Top,
      mShift.Y - Max(0, mEnclosing.Bottom + mShift.Y - ATargetClient.Bottom));
  end
  else
  begin
    mShift := TPoint.Zero;
  end;
  SetLength(Result, Length(AMoving));
  for mIndex := 0 to High(AMoving) do
  begin
    Result[mIndex] := TAtlasContainerWrap.IntoContainer(AMoving[mIndex], ATargetClient, TPoint.Zero);
    Result[mIndex].Offset(mShift);
  end;
end;

/// <summary>Indizes der Elemente mit TabOrder, nach TabOrder.</summary>
function Tabbed(const AItems: TArray<TAtlasReparentItem>): TArray<Integer>;
var
  mTabs: TArray<Integer>;
  mIndex: Integer;
begin
  mTabs := nil;
  SetLength(mTabs, Length(AItems));
  for mIndex := 0 to High(AItems) do
  begin
    mTabs[mIndex] := AItems[mIndex].TabOrder;
  end;
  Result := nil;
  for mIndex in TAtlasContainerWrap.ByTabOrder(mTabs) do
  begin
    if mTabs[mIndex] >= 0 then
    begin
      Result := Result + [mIndex];
    end;
  end;
end;

class function TAtlasReparent.TabOrders(const AMoving: TArray<TAtlasReparentItem>; const ABounds: TArray<TRect>;
  const AExisting: TArray<TAtlasReparentItem>; ARightToLeft: Boolean): TArray<TAtlasTabAssignment>;
var
  mNames: TArray<string>;
  mRects: TArray<TRect>;
  mIndex, mPosition: Integer;
begin
  mNames := nil;
  mRects := nil;
  for mIndex in Tabbed(AExisting) do
  begin
    mNames := mNames + [AExisting[mIndex].Name];
    mRects := mRects + [AExisting[mIndex].Bounds];
  end;
  for mIndex in Tabbed(AMoving) do
  begin
    mPosition := 0;
    while (mPosition < Length(mNames)) and not TAtlasTabOrder.ReadsBefore(ABounds[mIndex], mRects[mPosition],
      ARightToLeft) do
    begin
      Inc(mPosition);
    end;
    Insert(AMoving[mIndex].Name, mNames, mPosition);
    Insert(ABounds[mIndex], mRects, mPosition);
  end;
  Result := nil;
  SetLength(Result, Length(mNames));
  for mIndex := 0 to High(mNames) do
  begin
    Result[mIndex] := TAtlasTabAssignment.Create(mNames[mIndex], mIndex);
  end;
end;

function AnchorNotes(const AItem: TAtlasReparentItem; const ABounds: TRect;
  AWidth, AHeight: Integer): TArray<TAtlasReparentNote>;
var
  mNote: TAtlasReparentNote;
begin
  Result := nil;
  mNote.Name := AItem.Name;
  if (AItem.Align = TAtlasReparentAlign.None) and (TAtlasAnchorSide.Right in AItem.Anchors) and
    (ABounds.Right > AWidth) then
  begin
    mNote.Kind := TAtlasReparentNoteKind.AnchorRight;
    Result := Result + [mNote];
  end;
  if (AItem.Align = TAtlasReparentAlign.None) and (TAtlasAnchorSide.Bottom in AItem.Anchors) and
    (ABounds.Bottom > AHeight) then
  begin
    mNote.Kind := TAtlasReparentNoteKind.AnchorBottom;
    Result := Result + [mNote];
  end;
end;

function ClientCount(const AItems: TArray<TAtlasReparentItem>): Integer;
var
  mItem: TAtlasReparentItem;
begin
  Result := 0;
  for mItem in AItems do
  begin
    if mItem.Align = TAtlasReparentAlign.Client then
    begin
      Inc(Result);
    end;
  end;
end;

class function TAtlasReparent.Plan(const AMoving, AExisting: TArray<TAtlasReparentItem>; const ATargetClient: TRect;
  AMargin: Integer; ARightToLeft: Boolean): TAtlasReparentPlan;
var
  mRects, mInTarget: TArray<TRect>;
  mExisting: TArray<TAtlasReparentItem>;
  mNote: TAtlasReparentNote;
  mIndex: Integer;
begin
  Result := Default(TAtlasReparentPlan);
  if (ClientCount(AMoving) > 0) and (ClientCount(AMoving) + ClientCount(AExisting) > 1) then
  begin
    Result.Blocked := True;
    for mIndex := 0 to High(AMoving) do
    begin
      if AMoving[mIndex].Align = TAtlasReparentAlign.Client then
      begin
        mNote.Name := AMoving[mIndex].Name;
        mNote.Kind := TAtlasReparentNoteKind.SecondClient;
        Result.Notes := Result.Notes + [mNote];
      end;
    end;
    Exit;
  end;
  mRects := nil;
  SetLength(mRects, Length(AMoving));
  for mIndex := 0 to High(AMoving) do
  begin
    mRects[mIndex] := AMoving[mIndex].Bounds;
  end;
  mInTarget := Placement(mRects, ATargetClient, AMargin);
  Result.Bounds := mInTarget;
  for mIndex := 0 to High(AMoving) do
  begin
    Result.Notes := Result.Notes + AnchorNotes(AMoving[mIndex], mInTarget[mIndex], ATargetClient.Width,
      ATargetClient.Height);
  end;
  // Kinder des Ziels in dieselben Koordinaten wie mInTarget.
  mExisting := Copy(AExisting);
  for mIndex := 0 to High(mExisting) do
  begin
    mExisting[mIndex].Bounds := TAtlasContainerWrap.IntoContainer(mExisting[mIndex].Bounds, ATargetClient,
      TPoint.Zero);
  end;
  Result.TabOrders := TabOrders(AMoving, mInTarget, mExisting, ARightToLeft);
end;

{ TAtlasReparentService }

function TAtlasReparentService.CanTarget(const AMoving, ATargetChain: TArray<string>;
  const ACurrentParent: string): Boolean;
begin
  Result := TAtlasReparent.CanTarget(AMoving, ATargetChain, ACurrentParent);
end;

function TAtlasReparentService.Plan(const AMoving, AExisting: TArray<TAtlasReparentItem>;
  const ATargetClient: TRect; AMargin: Integer; ARightToLeft: Boolean): TAtlasReparentPlan;
begin
  Result := TAtlasReparent.Plan(AMoving, AExisting, ATargetClient, AMargin, ARightToLeft);
end;

end.
