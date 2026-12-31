/// <summary>Aktionen der IDE nach Name oder Tastenkürzel suchen.</summary>
/// <remarks>Nur im Hauptthread.</remarks>
unit Atlas.ToolsApi.Commands.IdeActions;

interface

uses
  System.Classes,
  System.Actions,
  Vcl.ActnList;

type
  TAtlasIdeActions = record
  public
    /// <summary>Aktion der IDE mit dem Namen AName (Groß-/Kleinschreibung zählt nicht); nil ohne oder bei leerem
    /// Namen.</summary>
    class function Find(const AName: string): TContainedAction; overload; static;
    /// <summary>Wie Find mit AName; ohne Treffer die erste Aktion mit dem Tastenkürzel AShortCut (0: keines).
    /// </summary>
    class function Find(const AName: string; AShortCut: TShortCut): TContainedAction; overload; static;
    /// <summary>Wie Find, in der Liste AList (nil erlaubt).</summary>
    class function FindIn(AList: TCustomActionList; const AName: string;
      AShortCut: TShortCut): TContainedAction; static;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI;

{ TAtlasIdeActions }

class function TAtlasIdeActions.Find(const AName: string): TContainedAction;
begin
  Result := Find(AName, 0);
end;

class function TAtlasIdeActions.Find(const AName: string; AShortCut: TShortCut): TContainedAction;
var
  mServices: INTAServices;
begin
  Result := nil;
  if Supports(BorlandIDEServices, INTAServices, mServices) then
  begin
    Result := FindIn(mServices.ActionList, AName, AShortCut);
  end;
end;

class function TAtlasIdeActions.FindIn(AList: TCustomActionList; const AName: string;
  AShortCut: TShortCut): TContainedAction;
var
  mIndex: Integer;
  mAction: TContainedAction;
begin
  Result := nil;
  if AList = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to AList.ActionCount - 1 do
  begin
    mAction := AList.Actions[mIndex];
    if (AName <> '') and SameText(mAction.Name, AName) then
    begin
      Exit(mAction);
    end;
    if (Result = nil) and (AShortCut <> 0) and (mAction is TCustomAction) and
      (TCustomAction(mAction).ShortCut = AShortCut) then
    begin
      Result := mAction;
    end;
  end;
end;

end.
