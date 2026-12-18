/// <summary>Eintrag einer Aktivitätsleiste aus Methodenreferenzen, ohne eigene Klasse je Fenster.</summary>
/// <remarks>
/// Eintrag einer Aktivitätsleiste (#3055) aus Methodenreferenzen: Base und Module bauen damit ihre IAtlasActivityItem
/// (Fenster „Atlas-Prüfung“, Gliederung, Suche, Tests …), ohne je Fenster eine eigene Klasse. Die Composition des
/// Moduls setzt die Teile und meldet den Eintrag über ihren Scope an; nach dem Abmelden ruft die Leiste nichts mehr
/// (Modulregel 3). Fehlt eine Referenz, gilt das Fenster als ausgeblendet, hat keinen Zähler bzw. der Aufruf tut
/// nichts. Newable. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.Core.Modules.ActivityItem;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.ActivityBar;

type
  /// <summary>Teile eines Eintrags; jedes Feld außer Info darf fehlen.</summary>
  TAtlasActivityItemParts = record
    Info: TAtlasActivityItemInfo;
    IsShown: TFunc<Boolean>;
    Show: TProc;
    Hide: TProc;
    /// <summary>Fenster auf der Seite der Leiste andocken (z. B. TAtlasIdeDockWindow.DockToSide).</summary>
    DockTo: TProc<TAtlasActivitySide>;
    Badge: TFunc<Integer>;
  end;

  TAtlasActivityItem = class(TInterfacedObject, IAtlasActivityItem)
  private
    FParts: TAtlasActivityItemParts;
  public
    /// <summary>Eintrag aus den Teilen AParts; fehlende Teile wirken nicht.</summary>
    constructor Create(const AParts: TAtlasActivityItemParts);
    /// <inheritdoc/>
    function Info: TAtlasActivityItemInfo;
    /// <inheritdoc/>
    function IsShown: Boolean;
    /// <inheritdoc/>
    procedure Show;
    /// <inheritdoc/>
    procedure Hide;
    /// <inheritdoc/>
    procedure DockTo(ASide: TAtlasActivitySide);
    /// <inheritdoc/>
    function Badge: Integer;
    /// <summary>Info mit Kennung, Text, Glyph, Vorgabe-Seite und Reihenfolge, ohne Tastenkürzel.</summary>
    class function NewInfo(const AId, ACaption: string; AGlyph: Integer; ASide: TAtlasActivitySide;
      AOrder: Integer): TAtlasActivityItemInfo; static;
  end;

implementation

{ TAtlasActivityItem }

constructor TAtlasActivityItem.Create(const AParts: TAtlasActivityItemParts);
begin
  inherited Create;
  FParts := AParts;
end;

class function TAtlasActivityItem.NewInfo(const AId, ACaption: string; AGlyph: Integer; ASide: TAtlasActivitySide;
  AOrder: Integer): TAtlasActivityItemInfo;
begin
  Result := Default(TAtlasActivityItemInfo);
  Result.Id := AId;
  Result.Caption := ACaption;
  Result.Glyph := AGlyph;
  Result.DefaultSide := ASide;
  Result.Order := AOrder;
end;

function TAtlasActivityItem.Info: TAtlasActivityItemInfo;
begin
  Result := FParts.Info;
end;

function TAtlasActivityItem.IsShown: Boolean;
begin
  Result := Assigned(FParts.IsShown) and FParts.IsShown();
end;

procedure TAtlasActivityItem.Show;
begin
  if Assigned(FParts.Show) then
  begin
    FParts.Show();
  end;
end;

procedure TAtlasActivityItem.Hide;
begin
  if Assigned(FParts.Hide) then
  begin
    FParts.Hide();
  end;
end;

procedure TAtlasActivityItem.DockTo(ASide: TAtlasActivitySide);
begin
  if Assigned(FParts.DockTo) then
  begin
    FParts.DockTo(ASide);
  end;
end;

function TAtlasActivityItem.Badge: Integer;
begin
  Result := 0;
  if Assigned(FParts.Badge) then
  begin
    Result := FParts.Badge();
  end;
end;

end.
