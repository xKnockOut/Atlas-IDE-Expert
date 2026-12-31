unit Atlas.IDE.Editor.Hover.Hosting.Layout.TestSupport;

// Gemeinsames der Tests des Hover-Satzes: Messung mit festen Werten (Breite je Zeichen UI 7, Editorschrift 8,
// halbfett 9, klein 6; Zeilenhöhe UI 15, Editorschrift 16, klein UI 13, klein Editorschrift 12), kurze Texte,
// Eingabe bei 96 dpi und eine Ansicht mit Fundstelle.

interface

uses
  System.Types,
  Atlas.IDE.Editor.Hover.Hosting.Items,
  Atlas.IDE.Editor.Hover.Hosting.Layout,
  Atlas.IDE.Editor.Hover.Hosting.Layout.Input,
  Atlas.IDE.Editor.Hover.Hosting.View,
  Atlas.IDE.Editor.Hover.Hosting.Texts,
  Atlas.IDE.Editor.Hover.Contract;

type
  /// <summary>Messung der Tests mit festen Werten je Schrift.</summary>
  TFakeMeasure = class(TInterfacedObject, IAtlasHoverMeasure)
  private
    FDeclaration: string;
    function Cum: TArray<Integer>;
  public
    constructor Create(const ADeclaration: string);
    function TextWidth(const AFace: TAtlasHoverFace; const AText: string): Integer;
    function TextHeight(const AFace: TAtlasHoverFace): Integer;
    function BlockHeight(const AText: string; AWidth: Integer): Integer;
    function DeclarationWidth(AFrom, ATill: Integer): Integer;
    function DeclarationLines(AWidth, AIndent: Integer): TArray<TPoint>;
  end;

/// <summary>Kurze Texte, an denen die Tests die Abschnitte erkennen.</summary>
function HoverTestTexts: TAtlasHoverTexts;
/// <summary>Eingabe für AView mit Breite AWidth bei 96 dpi, heller Farbe und den Texten der Tests.</summary>
function HoverTestInput(const AView: TAtlasHoverView; AWidth: Integer): TAtlasHoverInput;
/// <summary>Layout mit der Messung der Tests.</summary>
function BuildLayout(const AInput: TAtlasHoverInput): TAtlasHoverLayout;
/// <summary>Index des ersten Bausteins mit dem Text AText; -1 ohne.</summary>
function HoverItemOf(const ALayout: TAtlasHoverLayout; const AText: string): Integer;
/// <summary>Ansicht mit Fundstelle C:\a\U.pas, Zeile 4.</summary>
function ActionsView: TAtlasHoverView;

implementation

uses
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Style.Wrap;

{ TFakeMeasure }

constructor TFakeMeasure.Create(const ADeclaration: string);
begin
  inherited Create;
  FDeclaration := ADeclaration;
end;

function TFakeMeasure.Cum: TArray<Integer>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FDeclaration) + 1);
  for mIndex := 0 to Length(FDeclaration) do
  begin
    Result[mIndex] := 8 * mIndex;
  end;
end;

function TFakeMeasure.TextWidth(const AFace: TAtlasHoverFace; const AText: string): Integer;
begin
  case AFace.Font of
    TAtlasHoverFont.Ui:
      Result := 7 * Length(AText);
    TAtlasHoverFont.Mono:
      if AFace.Bold then
      begin
        Result := 9 * Length(AText);
      end
      else
      begin
        Result := 8 * Length(AText);
      end;
  else
    Result := 6 * Length(AText);
  end;
end;

function TFakeMeasure.TextHeight(const AFace: TAtlasHoverFace): Integer;
begin
  case AFace.Font of
    TAtlasHoverFont.Ui:
      Result := 15;
    TAtlasHoverFont.Mono:
      Result := 16;
    TAtlasHoverFont.SmallUi:
      Result := 13;
  else
    Result := 12;
  end;
end;

function TFakeMeasure.BlockHeight(const AText: string; AWidth: Integer): Integer;
begin
  Result := 15 * ((7 * Length(AText) + AWidth - 1) div AWidth);
end;

function TFakeMeasure.DeclarationWidth(AFrom, ATill: Integer): Integer;
begin
  Result := 8 * (ATill - AFrom);
end;

function TFakeMeasure.DeclarationLines(AWidth, AIndent: Integer): TArray<TPoint>;
begin
  Result := TAtlasWrap.AtSpaces(FDeclaration, Cum, AWidth, AIndent);
end;

function HoverTestTexts: TAtlasHoverTexts;
begin
  Result := Default(TAtlasHoverTexts);
  Result.Pinned := 'pinned';
  Result.Inheritance := 'Vererbung';
  Result.TargetType := 'Ziel %s';
  Result.Navigate := 'Go';
  Result.Usages := 'Us';
  Result.UsagesCount := '%d Us';
  Result.Copy := 'Cp';
  Result.CopySelection := 'Sel';
  Result.Help := 'H';
  Result.KeyUsages := 'U';
  Result.KeyCopy := 'C';
  Result.SourceAtlas := 'Atlas';
  Result.SourceInactive := 'inaktiv';
  Result.Stale := 'alt';
  Result.DebugPending := 'eval';
  Result.DebugExplaining := 'sucht';
  Result.DebugChecked := 'geprüft';
  Result.ReassignedOne := 'einmal %s';
  Result.ReassignedCount := '%d mal %s';
  Result.Facts.BindingsFrom := 'aus %s';
  Result.Facts.Wired := 'Verdrahtet:';
  Result.Facts.NoHandler := 'kein Handler';
  Result.Facts.Form := 'Formular';
  Result.Facts.Code := 'Code';
  Result.Facts.Cleared := 'gelöst in %s';
  Result.Facts.MoreEvents := '+ %d weitere';
  Result.Facts.Effects := 'Wirkungen:';
  Result.Facts.FirstSite := 'Erste Stelle:';
  Result.Facts.Raises := 'Kann auslösen (Tiefe %d)';
  Result.Facts.Rtl := 'RTL';
  Result.Facts.Incomplete := 'unvollständig';
  Result.Facts.Virtuals := '%d virtuell';
  Result.Facts.Pointers := '%d Zeiger';
  Result.Facts.Limit := 'Grenze';
  Result.Facts.MoreRaises := 'und %d weitere';
  Result.Facts.MembersHeading := 'Mitglieder';
  Result.Facts.MembersMethods := 'Methoden (%d)';
  Result.Facts.MembersMore := '+ %d weitere Mitglieder';
  Result.Facts.MembersOmitted := '%d nicht geladen';
  Result.Facts.MembersImplements := 'setzt um: %s';
  Result.Facts.MembersAll := 'Alle Mitglieder (%d)';
  Result.Facts.MembersPublished := 'published-Ansicht';
end;

function HoverTestInput(const AView: TAtlasHoverView; AWidth: Integer): TAtlasHoverInput;
begin
  Result := Default(TAtlasHoverInput);
  Result.View := AView;
  Result.Width := AWidth;
  Result.PPI := 96;
  Result.Colors := TAtlasColors.Light;
  Result.Texts := HoverTestTexts;
end;

function BuildLayout(const AInput: TAtlasHoverInput): TAtlasHoverLayout;
begin
  Result := TAtlasHoverLayout.Build(AInput, TFakeMeasure.Create(AInput.View.Data.Declaration));
end;

function HoverItemOf(const ALayout: TAtlasHoverLayout; const AText: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ALayout.Items) do
  begin
    if ALayout.Items[mIndex].Text = AText then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function ActionsView: TAtlasHoverView;
var
  mData: TAtlasHoverData;
begin
  mData := Default(TAtlasHoverData);
  mData.Declaration := 'x';
  mData.Location.Name := 'x';
  mData.Location.FileName := 'C:\a\U.pas';
  mData.Location.Line := 4;
  Result := TAtlasHoverView.Create(mData);
end;

end.
