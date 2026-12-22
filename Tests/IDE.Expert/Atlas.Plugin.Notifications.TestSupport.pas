/// <summary>Gemeinsame Hilfen der Tests zur Benachrichtigungszentrale.</summary>
unit Atlas.Plugin.Notifications.TestSupport;

interface

uses
  Atlas.Plugin.Notifications.Listeners;

/// <summary>Dem Modul gehören genau die Methodenreferenzen an AModule.</summary>
function OwnedIs(const AModule: TArray<Pointer>): TAtlasOwnedCode;

implementation

function OwnedIs(const AModule: TArray<Pointer>): TAtlasOwnedCode;
var
  mModule: TArray<Pointer>;
begin
  mModule := AModule;
  Result :=
    function(AReference: Pointer): Boolean
    var
      mCode: Pointer;
    begin
      Result := False;
      for mCode in mModule do
      begin
        Result := Result or (mCode = AReference);
      end;
    end;
end;

end.
