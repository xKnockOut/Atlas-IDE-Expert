unit Atlas.IDE.Welcome.Page.Layouts.TestSupport;

// Bereiche des Atlas-Layouts für die Tests der Anordnung.

interface

uses
  Atlas.IDE.Welcome.Page.Contract;

/// <summary>Alle Bereiche des Atlas-Layouts als sichtbare Bereiche.</summary>
function AtlasSections: TArray<TAtlasWelcomeSection>;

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

end.
