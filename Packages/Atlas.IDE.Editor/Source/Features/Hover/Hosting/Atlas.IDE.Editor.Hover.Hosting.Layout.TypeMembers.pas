/// <summary>Mitgliedertabelle im Hover über Records, Klassen und Interfaces, ohne VCL.</summary>
/// <remarks>
/// Mitgliedertabelle im Hover über Records, Klassen und Interfaces (#3076) ohne VCL, aus Data.Facts.TypeMembers:
///   - Kopf „MITGLIEDER“ mit dem Schalter „geerbte“ (derselbe wie bei den published-Mitgliedern).
///   - Felder und Properties je Zeile: Name (Verweis zur Deklaration), Typ, dahinter klein Zugriff, Zweig des
///     varianten Teils, class und Direktiven, rechts der deklarierende Typ bei geerbten; die ersten cFieldRows Zeilen,
///     „+ n weitere …“ zeigt alle.
///   - „Methoden (n) ▸“ zugeklappt; aufgeklappt je Methode, Konstruktor, Destruktor und Operator die Signatur.
///   - Darunter umgesetzte Interfaces und was der Server nicht mehr geschickt hat.
/// Tabelle und Methoden scrollen im Rollbereich der published-Mitglieder (Members, hover.membersMaxLines).
/// Komponenten zeigen zuerst die published-Ansicht mit dem Link „Alle Mitglieder (n)“; die Tabelle hat dann den Link
/// zurück. Beide schalten über die Klickfläche Published mit Ord(TAtlasHoverPublishedToggle.TypeMembers).</remarks>
unit Atlas.IDE.Editor.Hover.Hosting.Layout.TypeMembers;

interface

uses
  Atlas.Plugin.Style.Color,
  Atlas.IDE.Editor.Hover.Contract,
  Atlas.IDE.Editor.Hover.Hosting.Items,
  Atlas.IDE.Editor.Hover.Hosting.Layout.Facts;

type
  /// <summary>Satzstufe für die Mitglieder von Records, Klassen und Interfaces.</summary>
  TAtlasHoverTypeMembersPainter = class(TAtlasHoverFactsPainter)
  private
    /// <summary>Kleiner Link, der den Schalter Ord(AToggle) umlegt.</summary>
    procedure ToggleLink(const ACaption: string; AToggle: Integer);
    /// <summary>Setzt den Kopf „MITGLIEDER“ mit dem Schalter „geerbte“.</summary>
    procedure MembersHead;
    /// <summary>Text AText ab AX in AFace, als Verweis auf AJump (wenn ≥ 0).</summary>
    procedure JumpCell(AX: Integer; const AText: string; const AFace: TAtlasHoverFace; AColor: TAtlasColor;
      AJump: Integer);
    /// <summary>Deklarierender Typ rechtsbündig, wenn er nicht der gezeigte Typ ist; liefert die linke Kante.
    /// </summary>
    function DeclaringCell(const AMember: TAtlasHoverTypeMember; ARowHeight: Integer): Integer;
    /// <summary>Setzt eine Feldzeile: Name mit Sprung, Typ ab ATypeX und „deklariert in“.</summary>
    procedure FieldRow(const AMember: TAtlasHoverTypeMember; ATypeX: Integer);
    /// <summary>Setzt die Felder, ohne „alle“ nur die ersten Zeilen.</summary>
    procedure FieldRows;
    /// <summary>Setzt „Methoden (n)“, zugeklappt bzw. mit den Zeilen.</summary>
    procedure MethodRows;
    /// <summary>Setzt den Fuß: umgesetzte Interfaces, Zahl der ausgelassenen Mitglieder und den Verweis auf die
    /// published-Mitglieder.</summary>
    procedure MembersFoot;
  protected
    /// <summary>Mitgliedertabelle bzw. bei Komponenten der Link dorthin.</summary>
    procedure TypeMembers;
  end;

implementation

uses
  System.Types,
  System.SysUtils,
  System.Math,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Editor.Hover.Hosting.View,
  Atlas.IDE.Editor.Hover.Hosting.Layout.Painter;

const
  /// <summary>So viele Felder und Properties, bis „+ n weitere …“ geklickt ist.</summary>
  cFieldRows = 10;
  /// <summary>Bei 96 dpi: Abstand der Zeilen, vor dem deklarierenden Typ und vor dem Zusatz.</summary>
  cRowGap = 3;
  cDeclaredGap = 8;
  cDetailGap = 6;

{ TAtlasHoverTypeMembersPainter }

procedure TAtlasHoverTypeMembersPainter.ToggleLink(const ACaption: string; AToggle: Integer);
var
  mOldFont: TAtlasHoverFont;
begin
  mOldFont := BeginLinkRow;
  FlowLink(ACaption, FColors.Accent, TAtlasHoverHitKind.Published, AToggle);
  EndLinkRow(mOldFont);
end;

procedure TAtlasHoverTypeMembersPainter.MembersHead;
var
  mHeadFace, mSmallFace: TAtlasHoverFace;
  mChipWidth: Integer;
begin
  mHeadFace := TAtlasHoverFace.Create(TAtlasHoverFont.SmallMono, True, False);
  mSmallFace := TAtlasHoverFace.Create(TAtlasHoverFont.SmallUi, False, False);
  AddText(FLeft, FY + Scale(1), AnsiUpperCase(FInput.Texts.Facts.MembersHeading), mHeadFace, FColors.Muted);
  mChipWidth := Width(mSmallFace, FInput.Texts.PublishedInherited) + Scale(cAtlasChipPad);
  ToggleChip(FInput.Texts.PublishedInherited, not FInput.View.HideInherited, TAtlasHoverPublishedToggle.ShowInherited,
    FRight - mChipWidth);
  Inc(FY, Height(mSmallFace) + Scale(cHoverParagraphGap) + Scale(2));
end;

procedure TAtlasHoverTypeMembersPainter.JumpCell(AX: Integer; const AText: string; const AFace: TAtlasHoverFace;
  AColor: TAtlasColor; AJump: Integer);
var
  mItem: TAtlasHoverItem;
  mCell: TRect;
begin
  mCell := Rect(AX, FY, AX + Width(AFace, AText), FY + Height(AFace));
  mItem := NewItem(TAtlasHoverItemKind.Text, mCell, AColor);
  mItem.Text := AText;
  mItem.Face := AFace;
  if AJump >= 0 then
  begin
    MakeHot(mItem, TAtlasHoverHitKind.Jump, AJump, FColors.Accent);
    mItem.HotUnderline := True;
  end;
  Add(mItem);
  if AJump >= 0 then
  begin
    AddHit(TAtlasHoverHitKind.Jump, AJump, mCell);
  end;
end;

function TAtlasHoverTypeMembersPainter.DeclaringCell(const AMember: TAtlasHoverTypeMember;
  ARowHeight: Integer): Integer;
var
  mSmallMonoFace: TAtlasHoverFace;
begin
  Result := FRight;
  if SameText(AMember.DeclaringType, FData.Facts.TypeMembers.TypeName) or (AMember.DeclaringType = '') then
  begin
    Exit;
  end;
  mSmallMonoFace := TAtlasHoverFace.Create(TAtlasHoverFont.SmallMono, False, False);
  Result := FRight - Width(mSmallMonoFace, AMember.DeclaringType);
  AddText(Result, FY + (ARowHeight - Height(mSmallMonoFace)) div 2, AMember.DeclaringType, mSmallMonoFace,
    FColors.Muted);
  Dec(Result, Scale(cDeclaredGap));
end;

procedure TAtlasHoverTypeMembersPainter.FieldRow(const AMember: TAtlasHoverTypeMember; ATypeX: Integer);
var
  mMonoFace, mSmallFace: TAtlasHoverFace;
  mLimit, mX: Integer;
  mType: string;
begin
  mMonoFace := TAtlasHoverFace.Create(TAtlasHoverFont.Mono, False, False);
  mSmallFace := TAtlasHoverFace.Create(TAtlasHoverFont.SmallUi, False, False);
  mLimit := DeclaringCell(AMember, Height(mMonoFace));
  JumpCell(FLeft, AMember.Name, mMonoFace, FColors.Text, AMember.Jump);
  mType := Clipped(mMonoFace, AMember.TypeName, mLimit - ATypeX);
  AddText(ATypeX, FY, mType, mMonoFace, FColors.Accent);
  mX := ATypeX + Width(mMonoFace, mType) + Scale(cDetailGap);
  if (AMember.Detail <> '') and (mX < mLimit) then
  begin
    AddText(mX, FY + (Height(mMonoFace) - Height(mSmallFace)) div 2, Clipped(mSmallFace, AMember.Detail,
      mLimit - mX), mSmallFace, FColors.Muted);
  end;
  Inc(FY, Height(mMonoFace) + Scale(cRowGap));
end;

procedure TAtlasHoverTypeMembersPainter.FieldRows;
var
  mRows: TArray<Integer>;
  mShown, mRow, mTypeX: Integer;
  mMonoFace: TAtlasHoverFace;
begin
  mRows := FData.Facts.TypeMembers.Rows(False, not FInput.View.HideInherited);
  mShown := Length(mRows);
  if not FInput.View.AllTypeMembers then
  begin
    mShown := Min(mShown, cFieldRows);
  end;
  mMonoFace := TAtlasHoverFace.Create(TAtlasHoverFont.Mono, False, False);
  mTypeX := FLeft;
  for mRow := 0 to mShown - 1 do
  begin
    mTypeX := Max(mTypeX, FLeft + Width(mMonoFace, FData.Facts.TypeMembers.Members[mRows[mRow]].Name));
  end;
  Inc(mTypeX, Scale(cHoverItemGap));
  for mRow := 0 to mShown - 1 do
  begin
    FieldRow(FData.Facts.TypeMembers.Members[mRows[mRow]], mTypeX);
  end;
  if Length(mRows) > mShown then
  begin
    ToggleLink(Format(FInput.Texts.Facts.MembersMore, [Length(mRows) - mShown]),
      Ord(TAtlasHoverPublishedToggle.MoreTypeMembers));
  end;
end;

procedure TAtlasHoverTypeMembersPainter.MethodRows;
var
  mRows: TArray<Integer>;
  mHeadFace, mMonoFace: TAtlasHoverFace;
  mCaption: string;
  mCell: TRect;
  mItem: TAtlasHoverItem;
  mIndex, mLimit: Integer;
  mMember: TAtlasHoverTypeMember;
begin
  mRows := FData.Facts.TypeMembers.Rows(True, not FInput.View.HideInherited);
  if Length(mRows) = 0 then
  begin
    Exit;
  end;
  // „Methoden (n) ▸“: zugeklappt, Klick klappt auf.
  mHeadFace := TAtlasHoverFace.Create(TAtlasHoverFont.SmallMono, True, False);
  mCaption := Format(FInput.Texts.Facts.MembersMethods, [Length(mRows)]);
  if FInput.View.TypeMethodsOpen then
  begin
    mCaption := mCaption + ' ▾';
  end
  else
  begin
    mCaption := mCaption + ' ▸';
  end;
  Inc(FY, Scale(cRowGap));
  mCell := Rect(FLeft, FY, FLeft + Width(mHeadFace, mCaption), FY + Height(mHeadFace));
  mItem := NewItem(TAtlasHoverItemKind.Text, mCell, FColors.Muted);
  mItem.Text := mCaption;
  mItem.Face := mHeadFace;
  MakeHot(mItem, TAtlasHoverHitKind.Published, Ord(TAtlasHoverPublishedToggle.TypeMethods), FColors.Accent);
  Add(mItem);
  AddHit(TAtlasHoverHitKind.Published, Ord(TAtlasHoverPublishedToggle.TypeMethods), mCell);
  Inc(FY, Height(mHeadFace) + Scale(cHoverHeadGap));
  if not FInput.View.TypeMethodsOpen then
  begin
    Exit;
  end;
  mMonoFace := TAtlasHoverFace.Create(TAtlasHoverFont.Mono, False, False);
  for mIndex in mRows do
  begin
    mMember := FData.Facts.TypeMembers.Members[mIndex];
    mLimit := DeclaringCell(mMember, Height(mMonoFace));
    JumpCell(FLeft, Clipped(mMonoFace, mMember.Signature, mLimit - FLeft), mMonoFace, FColors.Text, mMember.Jump);
    Inc(FY, Height(mMonoFace) + Scale(cRowGap));
  end;
end;

procedure TAtlasHoverTypeMembersPainter.MembersFoot;
var
  mSmallFace: TAtlasHoverFace;
  mText: string;
begin
  mSmallFace := TAtlasHoverFace.Create(TAtlasHoverFont.SmallUi, False, False);
  Inc(FY, Scale(cRowGap));
  if Length(FData.Facts.TypeMembers.Interfaces) > 0 then
  begin
    mText := Format(FInput.Texts.Facts.MembersImplements, [string.Join(', ', FData.Facts.TypeMembers.Interfaces)]);
    AddText(FLeft, FY, Clipped(mSmallFace, mText, FRight - FLeft), mSmallFace, FColors.Muted);
    Inc(FY, Height(mSmallFace) + Scale(cRowGap));
  end;
  if FData.Facts.TypeMembers.Omitted > 0 then
  begin
    AddText(FLeft, FY, Format(FInput.Texts.Facts.MembersOmitted, [FData.Facts.TypeMembers.Omitted]), mSmallFace,
      FColors.Muted);
    Inc(FY, Height(mSmallFace) + Scale(cRowGap));
  end;
  // Komponenten: zurück zur published-Ansicht.
  if Length(FData.Members) > 0 then
  begin
    ToggleLink(FInput.Texts.Facts.MembersPublished, Ord(TAtlasHoverPublishedToggle.TypeMembers));
  end;
end;

procedure TAtlasHoverTypeMembersPainter.TypeMembers;
var
  mTop, mFirstItem, mFirstHit: Integer;
begin
  if not FData.Facts.TypeMembers.Found then
  begin
    Exit;
  end;
  if not FInput.View.TypeMembersShown then
  begin
    // Komponente in der published-Ansicht: Wechsel zur ganzen Tabelle.
    ToggleLink(Format(FInput.Texts.Facts.MembersAll, [Length(FData.Facts.TypeMembers.Members)]),
      Ord(TAtlasHoverPublishedToggle.TypeMembers));
    Exit;
  end;
  HorizontalLine(FY);
  Inc(FY, Scale(cHoverLineGap));
  MembersHead;
  mTop := FY;
  mFirstItem := FItemCount;
  mFirstHit := FHitCount;
  FieldRows;
  MethodRows;
  ClipScroll(FMembers, FInput.Members, mTop, mFirstItem, mFirstHit);
  MembersFoot;
  Inc(FY, Scale(cHoverParagraphGap));
  FX := FLeft;
end;

end.
