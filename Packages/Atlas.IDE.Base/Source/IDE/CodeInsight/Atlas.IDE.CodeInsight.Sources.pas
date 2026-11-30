unit Atlas.IDE.CodeInsight.Sources;

// Quellen von Vervollständigung und Parameter-Hint (Atlas.IDE.Base.Foundation.CodeInsight) aus der Registry: Der
// CodeInsight-Manager fragt sie bei jedem Aufruf und hält keinen Verweis, damit nach dem Abmelden nichts mehr in
// der Quelle landet (Modulregel 3). Nur im Hauptthread.

interface

uses
  Atlas.IDE.Base.Foundation.CodeInsight;

type
  TAtlasCodeInsightSources = class
  public
    /// <summary>Angemeldete Vervollständigung; nil ohne.</summary>
    class function Completion: IAtlasEditorCompletion; static;
    /// <summary>Angemeldeter Parameter-Hint; nil ohne.</summary>
    class function Signature: IAtlasEditorSignature; static;
  end;

implementation

uses
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions;

{ TAtlasCodeInsightSources }

class function TAtlasCodeInsightSources.Completion: IAtlasEditorCompletion;
begin
  TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasEditorCompletion, Result);
end;

class function TAtlasCodeInsightSources.Signature: IAtlasEditorSignature;
begin
  TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasEditorSignature, Result);
end;

end.
