cbuffer UniformBlock : register(b0, space1)
{
	float4x4 matrix_transform : packoffset(c0);
};

struct SPIRV_Cross_Input
{
	float3 pos : TEXCOORD0;
};

struct Output
{
	float3 tex_coord : TEXCOORD0;
	float4 pos : SV_Position;
};

Output main(float3 pos : TEXCOORD0)
{
	Output output;
	output.tex_coord = pos;
	output.pos = mul(matrix_transform, float4(pos, 1.0));
	return output;
}
