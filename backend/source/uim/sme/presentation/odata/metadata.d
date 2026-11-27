/// OData v4 CSDL ($metadata), generated at compile time from the annotated entity structs.
module uim.sme.presentation.odata.metadata;

import std.conv : to;
import std.traits : getUDAs, hasUDA;
import uim.sme.application.dtos : UserView;
import uim.sme.domain;
import uim.sme.presentation.odata.mapper : isTemporal;

enum odataNamespace = "SME";

/// All entity types exposed by the service.
alias ServiceEntities = AliasSeq!(CatalogEntities, UserView);

import std.meta : AliasSeq;

enum string metadataXml = buildMetadata();

private string buildMetadata()
{
    string types, sets;
    static foreach (T; ServiceEntities)
    {
        types ~= entityTypeXml!T();
        sets ~= `        <EntitySet Name="` ~ T.entitySet ~ `" EntityType="` ~ odataNamespace ~ `.` ~ T.entityType ~ `">` ~ "\n";
        static foreach (U; ServiceEntities)
            static if (referencesSet!(U, T.entitySet))
                sets ~= `          <NavigationPropertyBinding Path="` ~ U.entitySet ~ `" Target="` ~ U.entitySet ~ `"/>` ~ "\n";
        sets ~= "        </EntitySet>\n";
    }
    types ~= searchXml;
    sets ~= `        <FunctionImport Name="Search" Function="` ~ odataNamespace ~ `.Search" IncludeInServiceDocument="false"/>` ~ "\n";
    return `<?xml version="1.0" encoding="utf-8"?>
<edmx:Edmx Version="4.0" xmlns:edmx="http://docs.oasis-open.org/odata/ns/edmx">
  <edmx:DataServices>
    <Schema Namespace="` ~ odataNamespace ~ `" xmlns="http://docs.oasis-open.org/odata/ns/edm">
` ~ types ~ `      <EntityContainer Name="Container">
` ~ sets ~ `      </EntityContainer>
    </Schema>
  </edmx:DataServices>
</edmx:Edmx>
`;
}

private string entityTypeXml(T)()
{
    string s = `      <EntityType Name="` ~ T.entityType ~ `">` ~ "\n" ~ `        <Key><PropertyRef Name="ID"/></Key>` ~ "\n";
    static foreach (i, F; typeof(T.tupleof))
        static if (!hasUDA!(T.tupleof[i], Internal))
        {{
            enum field = __traits(identifier, T.tupleof[i]);
            string type;
            static if (is(F == string[])) type = "Collection(Edm.String)";
            else static if (is(F == bool)) type = "Edm.Boolean";
            else static if (is(F == int)) type = "Edm.Int32";
            else static if (is(F == long)) type = "Edm.Int64";
            else static if (is(F == string) && field.length > 4 && field[$ - 4 .. $] == "Date") type = "Edm.Date";
            else static if (is(F == string) && isTemporal!field()) type = "Edm.DateTimeOffset";
            else type = "Edm.String";
            s ~= `        <Property Name="` ~ odataName(field) ~ `" Type="` ~ type ~ `"`;
            static if (field == "id" || (hasUDA!(T.tupleof[i], Required) && !is(F == string[])))
                s ~= ` Nullable="false"`;
            static if (hasUDA!(T.tupleof[i], MaxLength))
                s ~= ` MaxLength="` ~ getUDAs!(T.tupleof[i], MaxLength)[0].value.to!string ~ `"`;
            if (type == "Edm.DateTimeOffset") s ~= ` Precision="0"`;
            s ~= "/>\n";
        }}
    // inverse navigation properties: every entity set that references T
    static foreach (U; ServiceEntities)
        static if (referencesSet!(U, T.entitySet))
            s ~= `        <NavigationProperty Name="` ~ U.entitySet ~ `" Type="Collection(` ~ odataNamespace ~ `.` ~ U.entityType ~ `)"/>` ~ "\n";
    return s ~ "      </EntityType>\n";
}

/// true if a field of U carries @Ref(set).
private template referencesSet(U, string set)
{
    private bool check()
    {
        bool r;
        static foreach (i, F; typeof(U.tupleof))
            static if (hasUDA!(U.tupleof[i], Ref))
                if (getUDAs!(U.tupleof[i], Ref)[0].entitySet == set) r = true;
        return r;
    }
    enum referencesSet = check();
}

private enum searchXml = `      <ComplexType Name="SearchResult">
        <Property Name="EntitySet" Type="Edm.String" Nullable="false"/>
        <Property Name="EntityType" Type="Edm.String" Nullable="false"/>
        <Property Name="ID" Type="Edm.String" Nullable="false"/>
        <Property Name="Label" Type="Edm.String"/>
        <Property Name="Field" Type="Edm.String"/>
        <Property Name="Snippet" Type="Edm.String"/>
        <Property Name="Score" Type="Edm.Int32"/>
      </ComplexType>
      <Function Name="Search">
        <Parameter Name="Query" Type="Edm.String" Nullable="false"/>
        <ReturnType Type="Collection(` ~ odataNamespace ~ `.SearchResult)" Nullable="false"/>
      </Function>
`;

unittest
{
    import std.algorithm.searching : canFind;
    static assert(metadataXml.canFind(`<EntitySet Name="Experts" EntityType="SME.Expert">`));
    static assert(metadataXml.canFind(`<Property Name="ThemeIDs" Type="Collection(Edm.String)"/>`));
    static assert(metadataXml.canFind(`<Property Name="StartDate" Type="Edm.Date"/>`));
    static assert(!metadataXml.canFind(`PasswordHash`));
    static assert(metadataXml.canFind(`<NavigationProperty Name="Products" Type="Collection(SME.Product)"/>`));
    static assert(metadataXml.canFind(`<FunctionImport Name="Search"`));
}
