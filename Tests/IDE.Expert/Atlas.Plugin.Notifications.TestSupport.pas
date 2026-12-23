/// <summary>Gemeinsame Hilfen der Tests zur Benachrichtigungszentrale.</summary>
unit Atlas.Plugin.Notifications.TestSupport;

interface

uses
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Listeners;

/// <summary>Dem Modul gehören genau die Methodenreferenzen an AModule.</summary>
function OwnedIs(const AModule: TArray<Pointer>): TAtlasOwnedCode;

/// <summary>Hat AItem ein Bild (#2455)? Ohne IAtlasNotificationPicture schlägt der Test fehl.</summary>
function HasPicture(const AItem: IAtlasNotification): Boolean;

implementation

uses
  System.SysUtils,
  DUnitX.TestFramework;

function HasPicture(const AItem: IAtlasNotification): Boolean;
var
  mSource: IAtlasNotificationPicture;
  mPicture: TAtlasNotificationPicture;
begin
  Assert.IsTrue(Supports(AItem, IAtlasNotificationPicture, mSource));
  mPicture := mSource.Picture();
  Result := Assigned(mPicture);
end;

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
