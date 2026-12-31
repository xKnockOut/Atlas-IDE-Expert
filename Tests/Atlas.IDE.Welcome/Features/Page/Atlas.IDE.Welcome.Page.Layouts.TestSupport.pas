unit Atlas.IDE.Welcome.Page.Layouts.TestSupport;

// Bereiche des Atlas-Layouts für die Tests der Anordnung.

interface

uses
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Layouts;

/// <summary>Alle Bereiche des Atlas-Layouts als sichtbare Bereiche.</summary>
function AtlasSections: TArray<TAtlasWelcomeSection>;

/// <summary>Übernimmt ANext nach ATarget, wenn AOk. Die Bearbeitungen liefern ihr Ergebnis als out-Parameter;
/// der darf nicht die Variable sein, auf der sie aufgerufen werden (er wird beim Aufruf geleert).</summary>
function Step(AOk: Boolean; var ATarget: TAtlasWelcomeLayouts; const ANext: TAtlasWelcomeLayouts): Boolean;

implementation

function AtlasSections: TArray<TAtlasWelcomeSection>;
var
  mSlot: TAtlasWelcomeSlot;
  mColumn: TAtlasWelcomeColumn;
begin
  Result := nil;
  for mSlot in TAtlasWelcomeLayout.Atlas.Slots do
  begin
    mColumn := TAtlasWelcomeColumn.Left;
    if mSlot.Column > 0 then
    begin
      mColumn := TAtlasWelcomeColumn.Right;
    end;
    Result := Result + [TAtlasWelcomeSection.Create(mSlot.Id, mSlot.Id, 10, mColumn, nil)];
  end;
end;

function Step(AOk: Boolean; var ATarget: TAtlasWelcomeLayouts; const ANext: TAtlasWelcomeLayouts): Boolean;
begin
  Result := AOk;
  if AOk then
  begin
    ATarget := ANext;
  end;
end;

end.
