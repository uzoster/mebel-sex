import mongoose from 'mongoose';
const schema = new mongoose.Schema({
  name: { uz:String, ru:String, en:String },
  slug: { type: String, unique: true, index: true }
},{timestamps:true});
export default mongoose.model('Category', schema);
