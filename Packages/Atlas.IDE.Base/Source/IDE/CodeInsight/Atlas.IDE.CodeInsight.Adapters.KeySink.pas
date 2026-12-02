unit Atlas.IDE.CodeInsight.Adapters.KeySink;

// Liste der Tasten der Editorbefehle (TAtlasEditorKeyList) als IAtlasEditorKeySink für die Gruppen aus
// IAtlasEditorKeyGroups (#2935). TAtlasIdeEditorKeys legt den Adapter bei jedem Neubelegen an; er lebt nur so lange.

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Foundation.EditorKeys,
  Atlas.IDE.Base.Commands.Hosting.KeyList;

type
  TAtlasEditorKeySinkAdapter = class(TInterfacedObject, IAtlasEditorKeySink)
  private
    FList: TAtlasEditorKeyList;
  public
    constructor Create(AList: TAtlasEditorKeyList);
    procedure AddKey(AFeature: TAtlasFeature; AKey: Integer; const AWhat: string; const AProc: TProc);
    procedure AddPriorityKey(AFeature: TAtlasFeature; AKey: Integer; const AWhat: string; const AProc: TProc;
      APriority: Boolean);
    procedure AddAttemptKey(AFeature: TAtlasFeature; AKey: Integer; const AWhat: string;
      const AAttempt: TFunc<Boolean>; ACheck: Boolean); overload;
    procedure AddAttemptKey(AFeature: TAtlasFeature; AKey: Integer; const AWhat: string;
      const AAttempt: TFunc<Boolean>); overload;
    procedure AddPriorityAttemptKey(AFeature: TAtlasFeature; AKey: Integer; const AWhat: string;
      const AAttempt: TFunc<Boolean>; APriority: Boolean);
  end;

implementation

constructor TAtlasEditorKeySinkAdapter.Create(AList: TAtlasEditorKeyList);
begin
  inherited Create;
  FList := AList;
end;

procedure TAtlasEditorKeySinkAdapter.AddKey(AFeature: TAtlasFeature; AKey: Integer; const AWhat: string;
  const AProc: TProc);
begin
  FList.AddKey(AFeature, AKey, AWhat, AProc);
end;

procedure TAtlasEditorKeySinkAdapter.AddPriorityKey(AFeature: TAtlasFeature; AKey: Integer; const AWhat: string;
  const AProc: TProc; APriority: Boolean);
begin
  FList.AddPriorityKey(AFeature, AKey, AWhat, AProc, APriority);
end;

procedure TAtlasEditorKeySinkAdapter.AddAttemptKey(AFeature: TAtlasFeature; AKey: Integer; const AWhat: string;
  const AAttempt: TFunc<Boolean>; ACheck: Boolean);
begin
  FList.AddAttemptKey(AFeature, AKey, AWhat, AAttempt, ACheck);
end;

procedure TAtlasEditorKeySinkAdapter.AddAttemptKey(AFeature: TAtlasFeature; AKey: Integer; const AWhat: string;
  const AAttempt: TFunc<Boolean>);
begin
  FList.AddAttemptKey(AFeature, AKey, AWhat, AAttempt);
end;

procedure TAtlasEditorKeySinkAdapter.AddPriorityAttemptKey(AFeature: TAtlasFeature; AKey: Integer;
  const AWhat: string; const AAttempt: TFunc<Boolean>; APriority: Boolean);
begin
  FList.AddPriorityAttemptKey(AFeature, AKey, AWhat, AAttempt, APriority);
end;

end.
