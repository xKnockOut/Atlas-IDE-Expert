/// <summary>Prüfpunkte des Moduls Editor für den Selbsttest.</summary>
/// <remarks>
/// Prüfpunkte des Moduls Editor für den Selbsttest (#3638), Teil der Komposition: legt die Quelle an
/// (Atlas.IDE.Editor.Adapters.SelfTestSource) und meldet sie über den Scope des Moduls an. Die Ansichten (Liste der
/// Vervollständigung, Tooltip, Parameter-Hint) bekommen beim Anlegen einen Meldeweg aus EditorProbe. Ohne das Modul
/// Selbsttest kostet das einen Eintrag in der Registry. Die Anmeldung des Moduls ruft StartEditorProbes, sein Abmelden
/// StopEditorProbes nach StopEditorComposition.</remarks>
unit Atlas.IDE.Editor.Shell.Composition.Probes;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.SelfTest;

/// <summary>Meldeweg für den Prüfpunkt AId (Konstanten in Adapters.SelfTestSource). Fragt die Quelle bei jeder
/// Meldung: vor StartEditorProbes und nach StopEditorProbes ohne Wirkung.</summary>
function EditorProbe(const AId: string): TAtlasSelfTestPublish;

/// <summary>Quelle anlegen und über AScope anmelden; mehrfacher Aufruf schadet nicht.</summary>
procedure StartEditorProbes(const AScope: IAtlasModuleScope);

/// <summary>Quelle abmelden und abhängen (Modulregel 3).</summary>
procedure StopEditorProbes;

implementation

uses
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Editor.Adapters.SelfTestSource;

var
  GSource: IAtlasEditorSelfTestSource;
  GRegistration: IAtlasRegistration;

function EditorProbe(const AId: string): TAtlasSelfTestPublish;
var
  mId: string;
begin
  mId := AId;
  Result :=
    procedure(const AValue: TAtlasSelfTestValue)
    begin
      if GSource <> nil then
      begin
        GSource.Publish(mId, AValue);
      end;
    end;
end;

procedure StartEditorProbes(const AScope: IAtlasModuleScope);
begin
  if GSource <> nil then
  begin
    Exit;
  end;
  GSource := TAtlasEditorSelfTestSource.Create;
  GRegistration := AScope.Provide(IAtlasSelfTestSource, GSource as IAtlasSelfTestSource);
end;

procedure StopEditorProbes;
begin
  if GRegistration <> nil then
  begin
    GRegistration.Revoke;
    GRegistration := nil;
  end;
  if GSource <> nil then
  begin
    GSource.Detach;
    GSource := nil;
  end;
end;

end.
