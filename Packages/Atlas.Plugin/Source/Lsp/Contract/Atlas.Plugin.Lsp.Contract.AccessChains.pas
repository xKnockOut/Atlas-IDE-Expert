/// <summary>Zugriffsketten einer Zugriffsverletzung als Contract, damit Contracts des Debuggers sie führen
/// dürfen.</summary>
/// <remarks>
/// Zugriffsketten einer Zugriffsverletzung (atlas/accessChains) als Contract, damit Contracts des Debuggers sie
/// führen dürfen (#3093); Atlas.Plugin.Lsp.AccessChains liest sie und führt die Typen als Alias weiter.
/// </remarks>
unit Atlas.Plugin.Lsp.Contract.AccessChains;

interface

type
  {$SCOPEDENUMS ON}
  TAtlasAvLinkKind = (Unknown, ClassRef, InterfaceRef, Pointer, DynArray);
  {$SCOPEDENUMS OFF}

  TAtlasAvField = record
    Name: string;
    /// <summary>Geschätzt vom Server; -1 = unbekannt.</summary>
    Offset: Integer;
  end;

  TAtlasAvLink = record
    Expression: string;
    Name: string;
    TypeName: string;
    Member: string;
    Kind: TAtlasAvLinkKind;
    Call: Boolean;
    ImplicitSelf: Boolean;
    IndexText: string;
    IndexPlain: Boolean;
    /// <summary>Bereich im Quelltext, 0-basiert (Zeichen in UTF-16).</summary>
    StartLine, StartCharacter, EndLine, EndCharacter: Integer;
    NameLine, NameCharacter: Integer;
    Fields: TArray<TAtlasAvField>;
  end;

  TAtlasAvChain = record
    Text: string;
    Links: TArray<TAtlasAvLink>;
  end;

  TAtlasAvChains = record
    Found: Boolean;
    Statements: Integer;
    Chains: TArray<TAtlasAvChain>;
  end;

implementation

end.
